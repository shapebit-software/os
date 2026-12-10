"""A user extension of ShapeBit's shell, in Python: what it shows, as lines
on its output, and what the person did, as lines on its input
(packages/user-extensions/README.md). It ends when its input does, as when
it is turned off.

    from shapebit.extension import Extension, button, value

    extension = Extension()
    extension.item("now", label="18°", icon="weather-clear", panel="details")
    extension.panel("details", [value("Wind", "12 km/h"), button("refresh", "Refresh")])

    @extension.on("row")
    def pressed(event):
        ...

    extension.run()
"""

import json
import sys
import threading

API = 1


def value(label, text, detail=""):
    return {"kind": "value", "label": label, "value": text, "detail": detail}


def info(label, detail=""):
    return {"kind": "info", "label": label, "detail": detail}


def toggle(id, label, on, detail=""):
    return {"kind": "toggle", "id": id, "label": label, "on": on, "detail": detail}


def choice(id, label, options, selected, detail=""):
    return {"kind": "choice", "id": id, "label": label, "options": options, "selected": selected, "detail": detail}


def slider(id, label, fraction, detail=""):
    return {"kind": "slider", "id": id, "label": label, "value": fraction, "detail": detail}


def button(id, label, action="Open", detail=""):
    return {"kind": "button", "id": id, "label": label, "action": action, "detail": detail}


def progress(label, fraction, detail=""):
    return {"kind": "progress", "label": label, "value": fraction, "detail": detail}


def image(picture, label="", detail=""):
    return {"kind": "image", "picture": picture, "label": label, "detail": detail}


def entries(id, label, items):
    """A list: items of {"id", "label", "detail", "icon"}."""
    return {"kind": "list", "id": id, "label": label, "entries": items}


class Extension:
    """Says hello, then what it shows; run() hands each event to what was
    registered for its kind: "tap" (an item), "row" (a row of a panel or of
    its settings), or "panel" (a panel opened or closed)."""

    def __init__(self, output=None, input=None):
        self.output = output or sys.stdout
        self.input = input or sys.stdin
        self.handlers = {}
        self.lock = threading.Lock()
        self.send({"hello": {"api": API}})

    def send(self, message):
        with self.lock:
            self.output.write(json.dumps(message) + "\n")
            self.output.flush()

    def item(self, id, label="", icon="", tooltip="", badge="", panel=None, place=None):
        item = {"id": id, "label": label, "icon": icon, "tooltip": tooltip, "badge": badge}
        if panel:
            item["panel"] = panel
        if place:
            item["place"] = place
        self.send({"item": item})

    def panel(self, id, rows):
        self.send({"panel": {"id": id, "rows": rows}})

    def settings(self, rows):
        self.send({"settings": {"rows": rows}})

    def notify(self, summary, body=""):
        self.send({"notify": {"summary": summary, "body": body}})

    def remove(self, item=None, panel=None):
        self.send({"remove": {key: name for key, name in (("item", item), ("panel", panel)) if name}})

    def on(self, kind):
        """Registers a function for events of a kind, as a decorator."""
        def register(function):
            self.handlers[kind] = function
            return function
        return register

    def handle(self, event):
        for kind in ("tap", "row", "panel"):
            if kind in event and kind in self.handlers:
                self.handlers[kind](event)

    def run(self, every=None, tick=None):
        """Hands on events until the input ends; with `every` seconds and
        `tick`, calls tick that often too."""
        stop = threading.Event()
        if every and tick:
            def ticking():
                while not stop.wait(every):
                    tick()
            threading.Thread(target=ticking, daemon=True).start()
        for line in self.input:
            try:
                event = json.loads(line).get("event")
            except ValueError:
                continue
            if isinstance(event, dict):
                self.handle(event)
        stop.set()
