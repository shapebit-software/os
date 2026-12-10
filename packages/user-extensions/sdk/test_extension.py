"""shapebit.extension: says hello first, then what it shows as one line each,
and hands each event to what was registered for its kind until its input
ends."""

import importlib.util
import io
import json

from testkit import package_dir

# Installed as shapebit.extension; here, by its file.
spec = importlib.util.spec_from_file_location("extension", package_dir(__file__) / "sdk/extension.py")
sdk = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sdk)


def lines(output):
    return [json.loads(line) for line in output.getvalue().splitlines()]


def test_it_says_hello_then_what_it_shows():
    output = io.StringIO()
    extension = sdk.Extension(output=output, input=io.StringIO())
    extension.item("now", label="18°", panel="details")
    extension.panel("details", [sdk.value("Wind", "12 km/h"), sdk.button("refresh", "Refresh")])
    extension.remove(item="now")
    said = lines(output)
    assert said[0] == {"hello": {"api": 1}}
    assert said[1]["item"] == {"id": "now", "label": "18°", "icon": "", "tooltip": "", "badge": "", "panel": "details"}
    assert said[2]["panel"]["rows"][1] == {"kind": "button", "id": "refresh", "label": "Refresh", "action": "Open", "detail": ""}
    assert said[3] == {"remove": {"item": "now"}}


def test_events_go_to_what_was_registered_until_the_input_ends():
    events = io.StringIO('{"event": {"row": "refresh"}}\nnot json\n{"event": {"tap": "now"}}\n{"other": 1}\n')
    extension = sdk.Extension(output=io.StringIO(), input=events)
    heard = []
    extension.on("row")(heard.append)
    extension.on("tap")(heard.append)
    extension.run()
    assert heard == [{"row": "refresh"}, {"tap": "now"}]
