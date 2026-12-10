// The panel of the displays' brightness (Brightness.qml), laid out as the
// sound's: for each display, the built-in one first, a sun, its name and
// brightness, and a slider.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.devices

BarPanel {
    id: panel

    // Each display: { label, value, set(value) }.
    readonly property var displays: [
        ...(Brightness.device ? [{ label: qsTr("Built-in display"), value: Brightness.value, set: v => Brightness.set(v) }] : []),
        ...Brightness.external.map(d => ({ label: Displays.byName(d.name)?.label || d.model || d.name, value: d.value,
                                          set: v => Brightness.setExternal(d.bus, v) })),
    ]

    onVisibleChanged: {
        if (visible)
            Brightness.refresh();
    }

    // Made again only when their number changes, so that a slider being
    // dragged stays.
    Repeater {
        model: panel.displays.length

        Row {
            id: display

            required property int index
            readonly property var modelData: panel.displays[index] ?? { label: "", value: 0, set: () => {} }

            width: parent.width
            spacing: 12

            Rectangle {
                id: sun

                width: 36
                height: 36
                color: Theme.veil(0.08)

                Icon {
                    anchors.centerIn: parent
                    color: Theme.ink
                    strokes: Brightness.icon
                }
            }

            Column {
                width: parent.width - sun.width - parent.spacing - 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 9

                Item {
                    width: parent.width
                    height: name.height

                    Text {
                        id: name
                        width: parent.width - percent.width - 8
                        elide: Text.ElideRight
                        text: display.modelData.label
                        color: Theme.inkSoft
                        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                    }
                    Text {
                        id: percent
                        anchors.right: parent.right
                        anchors.baseline: name.baseline
                        text: Math.round(display.modelData.value * 100) + "%"
                        color: Theme.inkFaint
                        font { family: Theme.mono; pixelSize: Theme.fontSize(10) }
                    }
                }

                Slider {
                    width: parent.width
                    value: display.modelData.value
                    onMoved: value => display.modelData.set(value)
                }
            }
        }
    }
}
