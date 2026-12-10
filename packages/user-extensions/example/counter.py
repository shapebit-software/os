#!/usr/bin/python3
"""An example user extension: a count on the bar, and a panel that adds one,
counts by itself, and shows how far it is to a hundred. Copy this folder to
~/.local/share/shapebit/extensions/ID/, with ID in manifest.json, or run
shapebit-extensions dev on it."""

from shapebit.extension import Extension, button, progress, toggle, value

extension = Extension()
count = 0
ticking = False


def show():
    extension.item("count", label=str(count), tooltip="Counter", panel="counter")
    extension.panel("counter", [
        value("Count", str(count)),
        button("add", "Add one", action="Add"),
        toggle("tick", "Count by itself", ticking, detail="One a second"),
        progress("To a hundred", min(count, 100) / 100),
    ])


@extension.on("row")
def row(event):
    global count, ticking
    if event["row"] == "add":
        count += 1
    elif event["row"] == "tick":
        ticking = bool(event.get("value"))
    show()
    if count == 100:
        extension.notify("A hundred", "The counter got there.")


def tick():
    global count
    if ticking:
        count += 1
        show()


show()
extension.run(every=1, tick=tick)
