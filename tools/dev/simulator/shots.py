"""`dev shots` (README.md): pictures of the desktop's surfaces in each
language, from the hidden simulator (simulate.py --headless), to see a
change in a language written right to left without a window: the desktop,
each Settings section, some of their pages, and each panel, as
build/simulator/shots/LANG/NAME.png.

Usage: dev shots [NAME...]   (LANGUAGES="en ar", the default; NAME is a
                             surface, such as settings-language or panel-sound,
                             or a prefix of names, such as settings; KEEP=1
                             leaves the hidden simulator running)"""

import json
import os
import sys
import time

from testkit import machines as machine
import simulate

# Each language by its main locale, as Settings offers it (packages/language).
LOCALES = {"en": "", "zh_CN": "zh_CN.UTF-8", "es": "es_ES.UTF-8", "ar": "ar_EG.UTF-8", "fr": "fr_FR.UTF-8",
           "ru": "ru_RU.UTF-8", "pt_BR": "pt_BR.UTF-8", "id": "id_ID.UTF-8", "ja": "ja_JP.UTF-8", "ko": "ko_KR.UTF-8",
           "tr": "tr_TR.UTF-8", "de": "de_DE.UTF-8", "it": "it_IT.UTF-8", "pl": "pl_PL.UTF-8", "bg": "bg_BG.UTF-8"}

SECTIONS = ["appearance", "bars", "windows", "notifications", "capture", "extensions", "accessibility", "account",
            "users", "assistant", "language", "keyboard", "display", "sound", "power", "network", "bluetooth",
            "apps", "downloads", "updates", "about"]
# Pages of sections, as SECTION/PAGE.
PAGES = ["keyboard/keyboards", "assistant/assistant-models", "assistant/assistant-skills", "network/wifi",
         "about/licenses"]
PANELS = ["apps", "notifications", "sound", "brightness", "battery", "microphone", "language", "accessibility",
          "account"]

# Each surface: the shell's IPC calls (shell.qml) that show it, and those that
# close it.
SURFACES = {"desktop": ([], [])}
SURFACES |= {f"settings-{s}": ([("settings", s)], [("closeSettings",)]) for s in SECTIONS}
SURFACES |= {f"page-{p.split('/')[1]}": ([("settings", p)], [("closeSettings",)]) for p in PAGES}
SURFACES |= {f"panel-{p}": ([("panel", p)], [("panel", "")]) for p in PANELS}


def chosen(names):
    """The surfaces named, each a name or the start of names."""
    if not names:
        return list(SURFACES)
    found = [s for s in SURFACES if any(s == n or s.startswith(n) for n in names)]
    if not found:
        sys.exit(f"error: no surface is named {' or '.join(names)}: expected one of {', '.join(SURFACES)}")
    return found


# Settings of the hidden home, as Settings writes them, for pictures of the
# surfaces alone: it never locks, nor turns the screen off or sleeps, while
# the shots run (packages/lock), and Welcome is done (packages/welcome).
SETTINGS = {"lock": {"autolock": "Never", "screenOff": "Never", "suspendPluggedIn": "Never", "suspendOnBattery": "Never"},
            "welcome": {"welcomed": True}}


def prepare(home):
    folder = home / ".config" / "shapebit"
    folder.mkdir(parents=True, exist_ok=True)
    for name, values in SETTINGS.items():
        path = folder / f"{name}.json"
        settings = json.loads(path.read_text()) if path.exists() else {}
        path.write_text(json.dumps(settings | values, indent=2))


def set_language(home, language):
    """The person's language, as Settings writes it (LanguageSettings.qml),
    and its environment, which the shell starts in (Locales.qml)."""
    folder = home / ".config" / "shapebit"
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / "language.json"
    settings = json.loads(path.read_text()) if path.exists() else {}
    settings.pop("language", None)
    locale = LOCALES[language]
    if locale:
        settings["language"] = locale
    path.write_text(json.dumps(settings, indent=2))
    environment = home / ".config" / "environment.d"
    environment.mkdir(parents=True, exist_ok=True)
    order = f"{language}:{language.split('_')[0]}:en" if "_" in language else f"{language}:en"
    text = f"LANG={locale}\nLC_MESSAGES={locale}\nLANGUAGE={order}\n" if locale else ""
    (environment / "language.conf").write_text(text)


def call(home, function, *arguments):
    simulate.as_person(home, *simulate.IPC, "call", "shell", function, *arguments, capture_output=True, check=True)


def shoot(home, path):
    """The compositor's picture: its own Wayland display, wayland-N."""
    path.parent.mkdir(parents=True, exist_ok=True)
    script = 'WAYLAND_DISPLAY=$(basename "$(ls -d "$XDG_RUNTIME_DIR"/wayland-? | head -1)") exec grim -'
    with path.open("wb") as out:
        simulate.as_person(home, "sh", "-c", script, stdout=out, check=True, timeout=30)


def main(argv):
    surfaces = chosen(argv)
    languages = (os.environ.get("LANGUAGES") or "en ar").split()
    unknown = [l for l in languages if l not in LOCALES]
    if unknown:
        sys.exit(f"error: LANGUAGES: {' '.join(unknown)}: expected some of {' '.join(LOCALES)}")
    out = machine.path("BUILD") / "simulator" / "shots"
    prepare(simulate.hidden_home())
    home = simulate.start_hidden()
    try:
        for language in languages:
            # A new generation of the shell, in the language from the start.
            set_language(home, language)
            call(home, "reload")
            time.sleep(3)
            for name in surfaces:
                show, close = SURFACES[name]
                for function, *arguments in show:
                    call(home, function, *arguments)
                time.sleep(1.5)
                shoot(home, out / language / f"{name}.png")
                for function, *arguments in close:
                    call(home, function, *arguments)
                time.sleep(0.3)
            print(f"{language}: {len(surfaces)} in {out / language}")
    finally:
        if not os.environ.get("KEEP"):
            simulate.stop_hidden()
