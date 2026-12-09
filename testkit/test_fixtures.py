"""The shared fixtures, with made-up services."""

import http.server
import json
import socket
import subprocess
import urllib.request

from testkit.fixtures import hyprland, serve
import pytest

pytestmark = pytest.mark.integration


class Hello(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(self.path.encode())


def test_serve_answers_at_its_url_until_it_is_stopped():
    server = serve(Hello)
    try:
        with urllib.request.urlopen(f"{server.url}/hello") as response:
            assert response.read() == b"/hello"
    finally:
        server.shutdown()
        server.server_close()


def test_hyprland_answers_a_question_as_json_until_it_is_stopped(tmp_path):
    server = hyprland(tmp_path, {"activewindow": {"class": "firefox"}})
    try:
        with socket.socket(socket.AF_UNIX) as client:
            client.connect(str(tmp_path / "hypr/test/.socket.sock"))
            client.sendall(b"j/activewindow")
            assert json.loads(b"".join(iter(lambda: client.recv(1024), b""))) == {"class": "firefox"}
        assert server.asked == ["activewindow"]
    finally:
        server.shutdown()
        server.server_close()


def test_the_http_server_fixture_serves_each_handler_on_its_own_port(http_server):
    first, second = http_server(Hello), http_server(Hello)
    assert first.url != second.url
    with urllib.request.urlopen(f"{second.url}/x") as response:
        assert response.read() == b"/x"


def test_the_system_bus_is_the_tests_own(system_bus):
    names = system_bus.list_names()
    assert "org.freedesktop.DBus" in names
    # A program started now finds the same bus, not the computer's.
    out = subprocess.run(["dbus-send", "--system", "--print-reply", "--dest=org.freedesktop.DBus", "/",
                          "org.freedesktop.DBus.GetId"], capture_output=True, text=True, check=True).stdout
    assert system_bus.get_object("org.freedesktop.DBus", "/").GetId(
        dbus_interface="org.freedesktop.DBus") in out


def test_a_fake_is_a_made_up_service_on_the_tests_bus(fake, system_bus):
    fake("upower")
    assert "org.freedesktop.UPower" in system_bus.list_names()
    # One of testkit's own, which adds what dbusmock's lacks.
    fake("networkmanager")
    manager = system_bus.get_object("org.freedesktop.NetworkManager", "/org/freedesktop/NetworkManager")
    assert manager.GetAllDevices(dbus_interface="org.freedesktop.NetworkManager") == []
