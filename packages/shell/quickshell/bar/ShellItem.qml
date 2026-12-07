// One item of a bar (ShellBar.qml), by its id (Shell.records): what an
// extension adds as an item (Extension.qml), made with its bar, whether it
// is half size, and its size (BarItem.qml). It shows as its record says
// (Shell.shows): on its screens, and, if it is needed only now and then,
// such as the battery without one, always or only then; and not while the
// quick actions open from the hot corner and it is one. A button after
// a widget on a band, such as one after the clock, stands a little apart
// from it, by its `apart`, 8 px unless it says.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

Item {
    id: item

    required property string modelData
    // The ShellBar; qmllint does not take a ShellBar for itself inside
    // ShellBar.qml, where items are made.
    required property var bar

    readonly property var entry: Extensions.items[modelData] ?? null
    // What makes it, which stays while the extension's items change.
    readonly property Component component: entry?.component ?? null
    // Half size stands two buttons across a bar deep enough (Shell.isHalf).
    readonly property bool half: Shell.isHalf(modelData)
    readonly property int size: half ? (bar.size - 4) / 2 : bar.size
    // The item, made, once this is.
    property Item made: null
    property bool ready

    readonly property real apart: {
        if (bar.dock || Shell.widgets.includes(modelData))
            return 0;
        const place = Shell.find(modelData);
        const before = place?.bar && place.index > 0 ? Shell.layout.bars[place.bar][place.align][place.index - 1] : "";
        return before && Shell.widgets.includes(before) ? entry?.apart ?? 8 : 0;
    }
    Layout.leftMargin: bar.vertical ? 0 : apart
    Layout.topMargin: bar.vertical ? apart : 0

    readonly property bool shown: Shell.shows(modelData, bar.modelData?.name ?? "")
        && !(entry?.tap && Settings.quickActions === "Hot corner")
    visible: shown
    implicitWidth: shown ? made?.implicitWidth ?? 0 : 0
    implicitHeight: shown ? made?.implicitHeight ?? 0 : 0

    function make() {
        made?.destroy();
        made = component ? component.createObject(item, {
            bar: Qt.binding(() => item.bar),
            itemId: item.modelData,
            half: Qt.binding(() => item.half),
            size: Qt.binding(() => item.size),
        }) : null;
        if (made) {
            made.width = Qt.binding(() => item.width);
            made.height = Qt.binding(() => item.height);
        }
    }

    onComponentChanged: if (ready)
        make()
    Component.onCompleted: {
        ready = true;
        make();
    }
    Component.onDestruction: made?.destroy()

    // A keyboard shortcut opens the item's panel (Shell.request), which has
    // the item's name.
    Connections {
        target: Shell

        function onRequested(name: string, screen: string) {
            if (name === item.modelData && screen === (item.bar.modelData?.name ?? "") && item.made)
                item.bar.open(name, item.made);
        }
    }
}
