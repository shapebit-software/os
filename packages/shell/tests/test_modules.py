"""The shell's QML modules (packages/shell/quickshell): no two types of one
module make each other, which qmllint passes but Quickshell refuses to load,
leaving no shell at all, as when Settings' rows drew Settings > Shell's
layout and the layout drew rows."""

import re

from testkit import package_dir

QUICKSHELL = package_dir(__file__) / "quickshell"


def types(folder):
    """The module's types by name, from its qmldir: { name: file }."""
    found = {}
    for line in (folder / "qmldir").read_text().splitlines():
        fields = line.split()
        if fields and fields[0] == "singleton":
            fields = fields[1:]
        if len(fields) == 2 and fields[1].endswith(".qml"):
            found[fields[0]] = folder / fields[1]
    return found


def made(path, names):
    """The types of the module that a file makes, as `Name {`."""
    text = re.sub(r"//.*", "", path.read_text())
    return {name for name in names if re.search(rf"(?<![\w.]){name}\s*\{{", text)} - {path.stem}


def cycle(graph):
    """A cycle in graph, { name: {names} }, as a list of names, or None."""
    state = {}

    def visit(name, trail):
        state[name] = "open"
        for other in sorted(graph[name]):
            if state.get(other) == "open":
                return trail[trail.index(other):] + [other]
            if other not in state:
                found = visit(other, trail + [other])
                if found:
                    return found
        state[name] = "done"
        return None

    for name in sorted(graph):
        if name not in state:
            found = visit(name, [name])
            if found:
                return found
    return None


def test_no_types_of_a_module_make_each_other():
    for qmldir in sorted(QUICKSHELL.rglob("qmldir")):
        names = types(qmldir.parent)
        graph = {name: made(path, names) for name, path in names.items()}
        assert cycle(graph) is None, f"{qmldir.parent.name}: {' → '.join(cycle(graph))}"


def test_a_cycle_is_found():
    assert cycle({"Row": {"Editor"}, "Editor": {"Row"}}) == ["Editor", "Row", "Editor"]
    assert cycle({"Window": {"Row"}, "Row": set()}) is None
