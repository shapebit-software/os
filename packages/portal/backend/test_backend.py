"""The portal backend, as packages/portal/Makefile installs it, on a session bus
of its own (python-dbusmock), with a made-up shell on its socket, a made-up
notification server and logind, a made-up Hyprland, and made-up grim, slurp, and fc-match:
what each portal asks the shell, and what it answers xdg-desktop-portal. It
proves the backend whatever it is written in."""

import importlib.util
import json
import os
import pathlib
import socket
import subprocess
import threading
import time

import dbus
import dbusmock
import pytest
from gi.repository import Gio, GLib
from testkit import package_dir, sibling
from testkit.fixtures import hyprland

pytestmark = pytest.mark.integration

HERE = package_dir(__file__)
NAME = "org.freedesktop.impl.portal.desktop.shell"
PATH = "/org/freedesktop/portal/desktop"
PORTAL = "org.freedesktop.impl.portal."
APP = "org.example.App"
CHOSEN, CANCELLED, ENDED = 0, 1, 2

# The commands the backend runs, made up: grim writes a picture, or, for a
# pixel, a PPM whose last bytes are red; slurp says where the person clicked,
# unless FAKES/no-pick is there; fc-match a family.
FAKES = {
    "grim": """#!/bin/sh
if [ "$1" = -g ]; then printf 'P6\\n1 1\\n255\\n\\377\\000\\000'; else printf picture > "$1"; fi
""",
    "slurp": """#!/bin/sh
[ -e "$(dirname "$0")/no-pick" ] && exit 1
echo '5,5 1x1'
""",
    "fc-match": """#!/bin/sh
case "$3" in
  'system\\-ui') echo 'IBM Plex Sans' ;;
  monospace) echo 'IBM Plex Mono' ;;
esac
""",
}

PALETTE = {"accents": {"default": "Blue", "custom": [0.6, 0.15],
                       "presets": {"Blue": [0.55, 0.2, 260], "Red": [0.6, 0.2, 25]}}}


@pytest.fixture(scope="module")
def program(tmp_path_factory):
    destination = tmp_path_factory.mktemp("portal")
    subprocess.run(["make", "-s", "-C", HERE, "install", f"DESTDIR={destination}"], check=True)
    return destination / "usr" / "libexec" / "desktop" / "portal"


@pytest.fixture(scope="module")
def buses():
    dbusmock.DBusTestCase.start_session_bus()
    dbusmock.DBusTestCase.start_system_bus()
    session = dbusmock.DBusTestCase.get_dbus(system_bus=False)
    notifications = dbusmock.DBusTestCase.spawn_server_template("notification_daemon", {}, stdout=subprocess.DEVNULL)
    logind = dbusmock.DBusTestCase.spawn_server_template("logind", {}, stdout=subprocess.DEVNULL)
    server = dbus.Interface(session.get_object("org.freedesktop.Notifications", "/org/freedesktop/Notifications"),
                            dbusmock.MOCK_IFACE)
    yield server
    for process, unused in (notifications, logind):
        process.terminate()
        process.wait()
    dbusmock.DBusTestCase.tearDownClass()


class Shell:
    """The shell's end of the socket: what it was asked, and what it answers,
    `reply`; with `reply` None, it never answers."""

    def __init__(self, path):
        self.asked = []
        self.reply = {}
        self.server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.server.bind(str(path))
        self.server.listen()
        threading.Thread(target=self.serve, daemon=True).start()

    def serve(self):
        while True:
            try:
                client, unused = self.server.accept()
            except OSError:
                return
            with client, client.makefile("rw") as stream:
                self.asked.append(json.loads(stream.readline()))
                if self.reply is None:
                    stream.readline()
                    continue
                stream.write(json.dumps(self.reply) + "\n")
                stream.flush()


class Portal:
    """The backend on the session bus, and its made-up world."""

    def __init__(self, program, root, notifications):
        self.root = root
        self.notifications = notifications
        self.runtime = root / "runtime"
        self.home = root / "home"
        self.config = self.home / ".config"
        self.data = root / "share"
        self.fakes = root / "fakes"
        for folder in (self.runtime / "desktop", self.home, self.config, self.data / "applications", self.fakes,
                       self.data / "desktop" / "themes", self.data / "desktop" / "shell", self.runtime / "hypr" / "test"):
            folder.mkdir(parents=True, exist_ok=True)
        for name, script in FAKES.items():
            (self.fakes / name).write_text(script)
            (self.fakes / name).chmod(0o755)
        (self.data / "applications" / f"{APP}.desktop").write_text(
            "[Desktop Entry]\nType=Application\nName=Example\nIcon=org.example.App\nExec=true\n")
        (self.data / "desktop" / "themes" / "palette.json").write_text(json.dumps(PALETTE))
        (self.data / "desktop" / "shell" / "defaults.json").write_text(json.dumps({"accent": "Blue"}))
        self.keyfile = self.config / "glib-2.0" / "settings" / "keyfile"
        self.keyfile.parent.mkdir(parents=True)
        self.keyfile.write_text("[org/gnome/desktop/interface]\ncolor-scheme='prefer-dark'\nfont-name='system-ui 11'\n")
        self.shell = Shell(self.runtime / "desktop" / "portal-test.sock")
        # Hyprland: its windows, and its events.
        self.windows = hyprland(self.runtime, {
            "activewindow": {"class": "org.example.App"},
            "clients": [{"class": "org.example.App"}, {"class": "org.example.Other"}, {"class": ""}]})
        self.hyprland = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.hyprland.bind(str(self.runtime / "hypr" / "test" / ".socket2.sock"))
        self.hyprland.listen()
        self.bus = Gio.DBusConnection.new_for_address_sync(
            os.environ["DBUS_SESSION_BUS_ADDRESS"],
            Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION, None, None)
        self.signals = []
        self.bus.signal_subscribe(None, None, None, PATH, None, Gio.DBusSignalFlags.NONE,
                                  lambda *a: self.signals.append((a[3], a[4], a[5].unpack())))
        environment = {
            **os.environ,
            "PATH": f"{self.fakes}:{os.environ['PATH']}",
            "HOME": str(self.home),
            "XDG_RUNTIME_DIR": str(self.runtime),
            "XDG_CONFIG_HOME": str(self.config),
            "XDG_DATA_HOME": str(self.home / ".local" / "share"),
            "XDG_DATA_DIRS": f"{self.data}:/usr/share",
            "WAYLAND_DISPLAY": "test",
            "HYPRLAND_INSTANCE_SIGNATURE": "test",
            "GSETTINGS_BACKEND": "keyfile",
            "LANG": "C.UTF-8",
            "LANGUAGE": "",
            "LC_ALL": "",
        }
        self.process = subprocess.Popen([program], env=environment)
        self.wait(lambda: self.owner() is not None, "the backend owns its name")
        self.calls = 0

    def owner(self):
        try:
            return self.bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                                      "GetNameOwner", GLib.Variant("(s)", (NAME,)), None, 0, 1000, None).unpack()[0]
        except GLib.Error:
            return None

    def pump(self, seconds=0.05):
        end = time.monotonic() + seconds
        context = GLib.MainContext.default()
        while time.monotonic() < end:
            context.iteration(False) or time.sleep(0.01)

    def wait(self, ready, what, timeout=10):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            if ready():
                return
            self.pump()
        raise AssertionError(f"waited in vain until {what}")

    def handle(self):
        self.calls += 1
        return f"/org/freedesktop/portal/desktop/request/1_1/t{self.calls}"

    def call(self, interface, method, signature, values, fds=None, path=PATH):
        """A method's reply, unpacked."""
        reply, unused = self.bus.call_with_unix_fd_list_sync(
            NAME, path, PORTAL + interface, method, GLib.Variant(signature, values) if signature else None,
            None, Gio.DBusCallFlags.NONE, 10000, fds, None)
        return reply.unpack() if reply else ()

    def call_later(self, interface, method, signature, values):
        """A method called without waiting: a list that gets its reply."""
        got = []
        self.bus.call(NAME, PATH, PORTAL + interface, method, GLib.Variant(signature, values), None,
                      Gio.DBusCallFlags.NONE, 10000, None, lambda bus, result: got.append(bus.call_finish(result).unpack()))
        return got

    def property(self, interface, name, path=PATH):
        return self.bus.call_sync(NAME, path, "org.freedesktop.DBus.Properties", "Get",
                                  GLib.Variant("(ss)", (PORTAL + interface, name)), None, 0, 5000, None).unpack()[0]

    def signal(self, name, timeout=5):
        self.wait(lambda: any(s[1] == name for s in self.signals), f"the signal {name}", timeout)
        return next(s for s in self.signals if s[1] == name)

    def stop(self):
        self.process.terminate()
        self.process.wait()
        self.shell.server.close()
        self.hyprland.close()
        self.windows.shutdown()
        self.windows.server_close()


@pytest.fixture
def portal(program, buses, tmp_path):
    buses.ClearCalls()
    portal = Portal(program, tmp_path, buses)
    yield portal
    portal.stop()


def file_options(**options):
    variants = {}
    for key, value in options.items():
        if key in ("current_folder", "current_file"):
            variants[key] = GLib.Variant("ay", value.encode() + b"\0")
        elif key == "filters":
            variants[key] = GLib.Variant("a(sa(us))", value)
        elif key == "current_filter":
            variants[key] = GLib.Variant("(sa(us))", value)
        elif isinstance(value, bool):
            variants[key] = GLib.Variant("b", value)
        else:
            variants[key] = GLib.Variant("s", value)
    return variants


# The file chooser ---------------------------------------------------------

TEXT = ("Text", [(0, "*.txt")])
PICTURES = ("Pictures", [(1, "image/png")])


def test_opening_files_asks_the_shell_and_answers_their_uris(portal):
    portal.shell.reply = {"paths": ["/tmp/a b.txt", "/tmp/c.png"], "filter": 1}
    response, results = portal.call("FileChooser", "OpenFile", "(osssa{sv})", (
        portal.handle(), APP, "", "Open a file", file_options(
            accept_label="Pick", multiple=True, filters=[TEXT, PICTURES], current_filter=PICTURES,
            current_folder="/tmp/folder")))
    question = portal.shell.asked[0]
    assert question["portal"] == "file-chooser" and question["save"] is False
    assert question["title"] == "Open a file" and question["accept"] == "Pick"
    assert question["multiple"] is True and question["folders"] is False
    assert question["filters"][0] == {"name": "Text", "patterns": ["*.txt"]}
    assert question["filters"][1]["name"] == "Pictures" and "*.png" in question["filters"][1]["patterns"]
    assert question["filter"] == 1 and question["folder"] == "/tmp/folder" and question["name"] == ""
    assert response == CHOSEN
    assert results["uris"] == ["file:///tmp/a%20b.txt", "file:///tmp/c.png"]
    assert results["current_filter"] == PICTURES


def test_saving_a_file_starts_from_the_current_one(portal):
    portal.shell.reply = {"paths": ["/tmp/notes.txt"]}
    response, results = portal.call("FileChooser", "SaveFile", "(osssa{sv})", (
        portal.handle(), APP, "", "Save", file_options(current_file="/home/me/old.txt", current_name="ignored")))
    question = portal.shell.asked[0]
    assert question["save"] is True and question["folder"] == "/home/me" and question["name"] == "old.txt"
    assert question["filters"] == [] and question["filter"] == 0
    assert (response, results) == (CHOSEN, {"uris": ["file:///tmp/notes.txt"]})


def test_a_filter_with_no_known_pattern_shows_everything(portal):
    portal.shell.reply = {"paths": []}
    portal.call("FileChooser", "OpenFile", "(osssa{sv})", (
        portal.handle(), APP, "", "Open", file_options(filters=[("Odd", [(1, "x-no/such-type")])])))
    assert portal.shell.asked[0]["filters"] == [{"name": "Odd", "patterns": ["*"]}]


def test_choosing_no_file_cancels_and_no_answer_ends(portal):
    portal.shell.reply = {"paths": []}
    assert portal.call("FileChooser", "OpenFile", "(osssa{sv})", (portal.handle(), APP, "", "Open", {})) == (CANCELLED, {})
    portal.shell.reply = {}
    assert portal.call("FileChooser", "OpenFile", "(osssa{sv})", (portal.handle(), APP, "", "Open", {})) == (ENDED, {})


def test_without_the_shell_a_question_ends(portal):
    (portal.runtime / "desktop" / "portal-test.sock").unlink()
    assert portal.call("FileChooser", "OpenFile", "(osssa{sv})", (portal.handle(), APP, "", "Open", {})) == (ENDED, {})


def test_closing_the_request_ends_the_question(portal):
    portal.shell.reply = None
    handle = portal.handle()
    got = portal.call_later("FileChooser", "OpenFile", "(osssa{sv})", (handle, APP, "", "Open", {}))
    portal.wait(lambda: portal.shell.asked, "the shell is asked")
    portal.wait(lambda: closable(portal, handle), "the request is there")
    portal.call("Request", "Close", None, None, path=handle)
    portal.wait(lambda: got, "the call is answered")
    assert got == [(ENDED, {})]
    # The request is gone with its answer.
    assert not closable(portal, handle)


def closable(portal, handle):
    try:
        xml = portal.bus.call_sync(NAME, handle, "org.freedesktop.DBus.Introspectable", "Introspect", None,
                                   None, 0, 2000, None).unpack()[0]
    except GLib.Error:
        return False
    return PORTAL + "Request" in xml


# Screenshots and colors ---------------------------------------------------

def test_a_screenshot_the_person_picks_comes_from_the_capture_overlay(portal):
    portal.shell.reply = {"path": "/tmp/shot.png"}
    result = portal.call("Screenshot", "Screenshot", "(ossa{sv})",
                         (portal.handle(), APP, "", {"interactive": GLib.Variant("b", True)}))
    assert portal.shell.asked == [{"portal": "screenshot"}]
    assert result == (CHOSEN, {"uri": "file:///tmp/shot.png"})
    portal.shell.reply = {"path": ""}
    result = portal.call("Screenshot", "Screenshot", "(ossa{sv})",
                         (portal.handle(), APP, "", {"interactive": GLib.Variant("b", True)}))
    assert result == (CANCELLED, {})


def test_a_screenshot_nobody_picks_is_the_whole_screen_in_screenshots(portal):
    response, results = portal.call("Screenshot", "Screenshot", "(ossa{sv})", (portal.handle(), APP, "", {}))
    assert response == CHOSEN and portal.shell.asked == []
    path = pathlib.Path(GLib.filename_from_uri(results["uri"])[0])
    assert path.parent == portal.home / "Pictures" / "Screenshots"
    assert path.name.startswith("Screenshot ") and path.suffix == ".png"
    assert path.read_text() == "picture"
    assert portal.property("Screenshot", "version") == 2


def test_picking_a_color_reads_the_pixel_clicked(portal):
    response, results = portal.call("Screenshot", "PickColor", "(ossa{sv})", (portal.handle(), APP, "", {}))
    assert (response, results) == (CHOSEN, {"color": (1.0, 0.0, 0.0)})
    (portal.fakes / "no-pick").touch()
    assert portal.call("Screenshot", "PickColor", "(ossa{sv})", (portal.handle(), APP, "", {})) == (CANCELLED, {})


# Questions ----------------------------------------------------------------

def test_open_with_offers_the_applications_and_answers_the_one_chosen(portal):
    portal.shell.reply = {"granted": True, "app": "org.example.Viewer"}
    options = {"filename": GLib.Variant("s", "notes.txt"), "content_type": GLib.Variant("s", "text/plain"),
               "last_choice": GLib.Variant("s", "org.example.Editor"),
               "activation_token": GLib.Variant("s", "token")}
    result = portal.call("AppChooser", "ChooseApplication", "(ossasa{sv})",
                         (portal.handle(), APP, "", ["org.example.Editor", "org.example.Viewer"], options))
    question = portal.shell.asked[0]
    assert question["portal"] == "question" and question["kind"] == "open-with"
    assert question["title"] == "Open “notes.txt” with" and question["subtitle"]
    assert question["body"] == "" and question["app"] == "org.example.Editor"
    assert question["apps"] == ["org.example.Editor", "org.example.Viewer"]
    assert (question["grant"], question["deny"]) == ("Open", "Cancel")
    assert result == (CHOSEN, {"choice": "org.example.Viewer", "activation_token": "token"})


def test_open_with_a_link_shows_it_and_refuses_an_application_not_offered(portal):
    portal.shell.reply = {"granted": True, "app": "org.example.Other"}
    result = portal.call("AppChooser", "ChooseApplication", "(ossasa{sv})",
                         (portal.handle(), APP, "", ["org.example.Viewer"], {"uri": GLib.Variant("s", "https://example.org")}))
    question = portal.shell.asked[0]
    assert question["title"] == "Open with" and question["subtitle"] == "" and question["body"] == "https://example.org"
    # Granted, but with nothing to open it with.
    assert result == (CHOSEN, {})
    assert portal.call("AppChooser", "UpdateChoices", "(oas)", (portal.handle(), ["a"])) == ()


def test_access_asks_with_the_choices_and_answers_them(portal):
    portal.shell.reply = {"granted": True, "choices": {"remember": "true"}}
    options = {"choices": GLib.Variant("a(ssa(ss)s)", [
        ("remember", "Remember", [], "false"),
        ("quality", "Quality", [("low", "Low"), ("high", "High")], "low")])}
    result = portal.call("Access", "AccessDialog", "(osssssa{sv})",
                         (portal.handle(), APP, "", "Use the camera?", "It sees you", "Body", options))
    question = portal.shell.asked[0]
    assert question["kind"] == "access" and question["icon"] == "org.example.App"
    assert (question["title"], question["subtitle"], question["body"]) == ("Use the camera?", "It sees you", "Body")
    assert (question["grant"], question["deny"]) == ("Allow", "Deny")
    assert question["choices"] == [
        {"id": "remember", "label": "Remember", "options": [], "value": "false"},
        {"id": "quality", "label": "Quality", "options": [{"id": "low", "label": "Low"}, {"id": "high", "label": "High"}],
         "value": "low"}]
    assert result == (CHOSEN, {"choices": [("remember", "true"), ("quality", "low")]})


def test_access_with_its_own_labels_refused_and_dismissed(portal):
    portal.shell.reply = {"granted": False}
    options = {"grant_label": GLib.Variant("s", "Yes"), "deny_label": GLib.Variant("s", "No"),
               "icon": GLib.Variant("s", "camera")}
    result = portal.call("Access", "AccessDialog", "(osssssa{sv})", (portal.handle(), "", "", "T", "S", "B", options))
    question = portal.shell.asked[0]
    assert (question["grant"], question["deny"], question["icon"]) == ("Yes", "No", "camera")
    assert result == (CANCELLED, {})
    portal.shell.reply = {}
    assert portal.call("Access", "AccessDialog", "(osssssa{sv})", (portal.handle(), "", "", "T", "S", "B", {}))[0] == ENDED


def test_the_persons_details_are_shared_only_when_they_agree(portal):
    portal.shell.reply = {"granted": True, "id": "me", "name": "Me", "image": "/home/me/face.png"}
    result = portal.call("Account", "GetUserInformation", "(ossa{sv})",
                         (portal.handle(), APP, "", {"reason": GLib.Variant("s", "To greet you")}))
    question = portal.shell.asked[0]
    assert question["kind"] == "account" and question["title"] == "Share your details?"
    assert question["subtitle"] == "Example asks for your name and picture."
    assert question["body"] == "To greet you" and (question["grant"], question["deny"]) == ("Share", "Cancel")
    assert result == (CHOSEN, {"id": "me", "name": "Me", "image": "file:///home/me/face.png"})
    portal.shell.reply = {"granted": False}
    assert portal.call("Account", "GetUserInformation", "(ossa{sv})", (portal.handle(), "", "", {})) == (CANCELLED, {})
    assert portal.shell.asked[1]["subtitle"] == "An application asks for your name and picture."


def test_running_in_the_background_follows_the_windows_and_asks(portal):
    (states,) = portal.call("Background", "GetAppState", "()", ())
    assert states == {APP: 2, "org.example.Other": 1}
    for reply, result in (({"granted": True}, 1), ({"granted": False}, 0), ({}, 2)):
        portal.shell.reply = reply
        response, results = portal.call("Background", "NotifyBackground", "(oss)", (portal.handle(), APP, ""))
        assert (response, results) == (CHOSEN, {"result": result})
    question = portal.shell.asked[0]
    assert question["kind"] == "background" and question["title"] == "Example is running in the background"
    assert (question["grant"], question["deny"]) == ("Allow", "Quit")


def test_windows_opening_tell_the_portal_which_applications_run(portal):
    client, unused = portal.hyprland.accept()
    with client:
        client.sendall(b"workspace>>2\nopenwindow>>1,2,org.example.App,Example\n")
        portal.signal("RunningApplicationsChanged")
    assert [s for s in portal.signals if s[1] == "RunningApplicationsChanged"]


def test_a_launcher_is_added_with_the_name_the_person_gives(portal):
    portal.shell.reply = {"granted": True, "fields": {"name": " My app "}}
    icon = GLib.Variant("v", GLib.Variant("(sv)", ("themed", GLib.Variant("as", ["web-browser"]))))
    options = {"launcher_type": GLib.Variant("u", 2), "target": GLib.Variant("s", "https://example.org")}
    response, results = portal.call("DynamicLauncher", "PrepareInstall", "(osssva{sv})",
                                    (portal.handle(), APP, "", "Example site", icon.get_variant(), options))
    question = portal.shell.asked[0]
    assert question["kind"] == "launcher" and question["icon"] == "web-browser" and question["image"] == ""
    assert question["title"] == "Add to Apps?" and question["subtitle"] == "Example adds a launcher to Apps."
    assert question["body"] == "https://example.org"
    assert question["fields"] == [{"id": "name", "label": "Name", "value": "Example site", "readOnly": False}]
    assert response == CHOSEN and results["name"] == "My app"
    assert results["icon"] == ("themed", ["web-browser"])
    assert portal.call("DynamicLauncher", "RequestInstallToken", "(sa{sv})", (APP, {})) == (2,)
    assert portal.property("DynamicLauncher", "SupportedLauncherTypes") == 3


def test_a_launchers_picture_is_kept_in_the_runtime_folder(portal):
    portal.shell.reply = {"granted": True, "fields": {"name": ""}}
    icon = GLib.Variant("(sv)", ("bytes", GLib.Variant("ay", b"\x89PNG data")))
    options = {"editable_name": GLib.Variant("b", False)}
    response, results = portal.call("DynamicLauncher", "PrepareInstall", "(osssva{sv})",
                                    (portal.handle(), APP, "", "Example", icon, options))
    question = portal.shell.asked[0]
    image = pathlib.Path(question["image"])
    assert question["icon"] == "org.example.App" and question["body"] == ""
    assert image.parent == portal.runtime / "desktop" / "icons" and image.read_bytes() == b"\x89PNG data"
    assert question["fields"][0]["readOnly"] is True
    assert response == CHOSEN and results["name"] == "Example"


# Keeping awake ------------------------------------------------------------

def test_inhibiting_holds_logind_back_until_the_request_closes(portal):
    handle = portal.handle()
    assert portal.call("Inhibit", "Inhibit", "(ossua{sv})", (handle, APP, "", 8 | 4, {"reason": GLib.Variant("s", "Video")})) == ()
    portal.wait(lambda: closable(portal, handle), "the request is there")
    portal.call("Request", "Close", None, None, path=handle)
    portal.wait(lambda: not closable(portal, handle), "the request is gone")


def test_a_monitor_tells_the_session_is_running(portal):
    session = "/org/freedesktop/portal/desktop/session/1_1/s1"
    assert portal.call("Inhibit", "CreateMonitor", "(ooss)", (portal.handle(), session, APP, "")) == (CHOSEN,)
    unused, unused, (path, state) = portal.signal("StateChanged")
    assert path == session and state == {"screensaver-active": False, "session-state": 1}
    assert portal.call("Inhibit", "QueryEndResponse", "(o)", (session,)) == ()
    assert portal.property("Session", "version", path=session) == 1
    portal.call("Session", "Close", None, None, path=session)


# The wallpaper ------------------------------------------------------------

def test_a_wallpaper_set_is_kept_and_one_refused_is_not(portal):
    picture = portal.root / "picture.jpg"
    picture.write_text("pixels")
    wallpapers = portal.home / ".local" / "share" / "desktop" / "wallpapers"
    portal.shell.reply = {"granted": True}
    result = portal.call("Wallpaper", "SetWallpaperURI", "(osssa{sv})",
                         (portal.handle(), APP, "", picture.as_uri(), {"show-preview": GLib.Variant("b", True)}))
    question = portal.shell.asked[0]
    assert result == (CHOSEN,)
    assert question["kind"] == "wallpaper" and question["preview"] is True
    assert question["title"] == "Set as wallpaper?" and question["subtitle"] == "Example sets the wallpaper."
    kept = list(wallpapers.iterdir())
    assert [p.suffix for p in kept] == [".jpg"] and kept[0].read_text() == "pixels"
    assert question["image"] == str(kept[0])
    portal.shell.reply = {"granted": False}
    result = portal.call("Wallpaper", "SetWallpaperURI", "(osssa{sv})", (portal.handle(), APP, "", picture.as_uri(), {}))
    assert result == (CANCELLED,)
    assert list(wallpapers.iterdir()) == kept
    missing = portal.root / "missing.jpg"
    assert portal.call("Wallpaper", "SetWallpaperURI", "(osssa{sv})", (portal.handle(), APP, "", missing.as_uri(), {})) == (ENDED,)


# Notifications ------------------------------------------------------------

def notified(portal, method):
    return [call for call in portal.notifications.GetMethodCalls(method)]


def test_a_notification_goes_to_the_shells_server(portal):
    notification = {
        "title": GLib.Variant("s", "Done"),
        "markup-body": GLib.Variant("s", "<b>All</b> &amp; well"),
        "priority": GLib.Variant("s", "urgent"),
        "category": GLib.Variant("s", "transfer.complete"),
        "icon": GLib.Variant("(sv)", ("themed", GLib.Variant("as", ["emblem-ok"]))),
        "default-action": GLib.Variant("s", "app.open"),
        "buttons": GLib.Variant("aa{sv}", [{"label": GLib.Variant("s", "Show"), "action": GLib.Variant("s", "app.show")}]),
    }
    assert portal.call("Notification", "AddNotification", "(ssa{sv})", (APP, "n1", notification)) == ()
    portal.wait(lambda: notified(portal, "Notify"), "the server is told")
    unused, args = notified(portal, "Notify")[0]
    name, replaces, icon, title, body, actions, hints, timeout = args
    assert (name, replaces, icon, title, body) == ("Example", 0, "emblem-ok", "Done", "All & well")
    assert list(actions) == ["default", "", "0", "Show"]
    assert hints["desktop-entry"] == APP and hints["urgency"] == 2 and hints["category"] == "transfer.complete"
    assert timeout == -1
    assert portal.property("Notification", "version") == 2
    assert portal.property("Notification", "SupportedOptions") == {}


def test_a_click_on_a_notification_tells_the_application_and_removing_closes_it(portal):
    notification = {"title": GLib.Variant("s", "Hi"), "body": GLib.Variant("s", "There"),
                    "default-action": GLib.Variant("s", "open-it"),
                    "default-action-target": GLib.Variant("v", GLib.Variant("s", "target"))}
    server_id = 42
    portal.notifications.AddMethod("org.freedesktop.Notifications", "Notify", "susssasa{sv}i", "u", f"ret = {server_id}")
    portal.call("Notification", "AddNotification", "(ssa{sv})", (APP, "n2", notification))
    portal.wait(lambda: notified(portal, "Notify"), "the server is told")
    portal.pump(0.3)
    portal.notifications.EmitSignal("org.freedesktop.Notifications", "ActionInvoked", "us",
                                    [dbus.UInt32(server_id), "default"])
    unused, unused, (app, id_, action, parameter) = portal.signal("ActionInvoked")
    assert (app, id_, action) == (APP, "n2", "open-it")
    assert parameter[0] == "target"
    portal.call("Notification", "RemoveNotification", "(ss)", (APP, "n2"))
    portal.wait(lambda: notified(portal, "CloseNotification"), "the server closes it")
    assert int(notified(portal, "CloseNotification")[0][1][0]) == server_id


# Settings -----------------------------------------------------------------

def test_settings_are_gnomes_with_its_fonts_as_families(portal):
    (scheme,) = portal.call("Settings", "Read", "(ss)", ("org.gnome.desktop.interface", "color-scheme"))
    assert scheme == "prefer-dark"
    (font,) = portal.call("Settings", "Read", "(ss)", ("org.gnome.desktop.interface", "font-name"))
    assert font == "IBM Plex Sans 11"
    with pytest.raises(GLib.Error, match="NotFound"):
        portal.call("Settings", "Read", "(ss)", ("org.gnome.desktop.interface", "no-such-key"))
    assert portal.property("Settings", "version") == 2


def test_the_appearance_is_the_scheme_the_accent_contrast_and_motion(portal):
    (found,) = portal.call("Settings", "ReadAll", "(as)", (["org.freedesktop.appearance"],))
    assert list(found) == ["org.freedesktop.appearance"]
    appearance = found["org.freedesktop.appearance"]
    assert appearance["color-scheme"] == 1 and appearance["contrast"] == 0 and appearance["reduced-motion"] == 0
    accent = appearance["accent-color"]
    assert len(accent) == 3 and all(0 <= c <= 1 for c in accent) and accent[2] > accent[0]
    (some,) = portal.call("Settings", "ReadAll", "(as)", (["org.gnome.desktop.*"],))
    assert "org.gnome.desktop.interface" in some and "org.freedesktop.appearance" not in some


def test_the_accent_is_the_color_themes_resolves(portal):
    path = sibling("themes", __file__) / "format" / "resolve.py"
    spec = importlib.util.spec_from_file_location("resolve", path)
    resolve = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(resolve)
    accents = PALETTE["accents"]
    chosen = [(name, lch) for name, lch in accents["presets"].items()] + [("Custom", [*accents["custom"], 40])]
    for accent, lch in chosen:
        (portal.config / "desktop").mkdir(exist_ok=True)
        (portal.config / "desktop" / "shell.json").write_text(json.dumps({"accent": accent, "accentHue": 40}))

        def resolved():
            (rgb,) = portal.call("Settings", "Read", "(ss)", ("org.freedesktop.appearance", "accent-color"))
            return "#" + "".join(f"{round(255 * x):02x}" for x in rgb) == resolve.oklch(*lch)
        portal.wait(resolved, f"the accent {accent}")


def test_a_new_accent_and_a_changed_setting_are_told(portal):
    (before,) = portal.call("Settings", "Read", "(ss)", ("org.freedesktop.appearance", "accent-color"))
    (portal.config / "desktop").mkdir(exist_ok=True)
    (portal.config / "desktop" / "shell.json").write_text(json.dumps({"accent": "Red"}))
    unused, unused, (namespace, key, value) = portal.signal("SettingChanged")
    assert (namespace, key) == ("org.freedesktop.appearance", "accent-color") and value != before and value[0] > value[2]
    portal.signals.clear()
    portal.keyfile.write_text("[org/gnome/desktop/interface]\ncolor-scheme='prefer-light'\nfont-name='system-ui 11'\n")
    portal.wait(lambda: ("org.gnome.desktop.interface", "color-scheme", "prefer-light")
                in [s[2] for s in portal.signals if s[1] == "SettingChanged"], "the scheme is told")
