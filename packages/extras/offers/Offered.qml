pragma Singleton
import QtQuick
import Quickshell

// The extras Welcome offers (extension.qml's step), fixed when it opens, so
// that its steps stay the same while they download, those that this person
// may download and that are not in; and those kept, on at first unless the
// computer has too little memory for one; and what was kept, for the install
// step (Setup.qml).
Singleton {
    id: offered

    property var list: []
    property list<string> kept
    readonly property var choices: list.filter(e => kept.includes(e.id))
        .map(e => ({ kind: "extra", target: e.id, name: e.name, label: `${e.name} · ${Extras.sizeOf(e)}`,
            installed: Extras.list.find(x => x.id === e.id)?.installed ?? false }))

    function offer() {
        list = Extras.writable ? Extras.missing.filter(e => e.welcome !== false) : [];
        kept = list.filter(e => e.fits !== false).map(e => e.id);
    }

    function toggle(id: string) {
        kept = kept.includes(id) ? kept.filter(k => k !== id) : [...kept, id];
    }

    // At login, the list may come after Welcome opens.
    Connections {
        target: Extras

        function onListedChanged() {
            offered.offer();
        }
    }
}
