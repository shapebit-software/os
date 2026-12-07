// Options side by side in Settings, the selected one raised. To the
// keyboard it is one stop, as radio buttons are: the selected option takes
// the focus, and the arrow keys choose the one beside it.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.controls
import qs.services

FocusScope {
    id: choice

    // Each option is a label, or [label, value].
    property var options: []
    property var selected
    // What it chooses, for a screen reader, such as its row's label.
    property string name
    signal picked(var value)

    readonly property int current: options.findIndex(o => (Array.isArray(o) ? o[1] : o) === selected)

    function pickAt(index: int) {
        const o = options[Math.max(0, Math.min(options.length - 1, index))];
        if (o !== undefined)
            picked(Array.isArray(o) ? o[1] : o);
    }

    width: frame.width
    height: frame.height
    activeFocusOnTab: true

    Accessible.role: Accessible.Grouping
    Accessible.name: name
    Keys.onLeftPressed: pickAt(current - 1)
    Keys.onUpPressed: pickAt(current - 1)
    Keys.onRightPressed: pickAt(current + 1)
    Keys.onDownPressed: pickAt(current + 1)

    Rectangle {
        id: frame

        width: row.width + 4
        height: row.height + 4
        color: Theme.fill

        FocusRing {
            visible: choice.activeFocus
        }

        Row {
            id: row

            anchors.left: parent.left
            anchors.leftMargin: 2
            y: 2
            spacing: 2

            Repeater {
                model: choice.options

                Item {
                    id: option

                    required property int index
                    // Read from the options themselves: a Repeater's modelData
                    // of an [label, value] pair is no JavaScript array to
                    // Array.isArray, and as a string it is garbled.
                    readonly property var entry: choice.options[index]
                    readonly property string label: Array.isArray(entry) ? entry[0] : entry
                    readonly property var value: Array.isArray(entry) ? entry[1] : entry
                    readonly property bool current: choice.selected === value

                    width: text.width + 20
                    height: 26
                    focus: current

                    Accessible.role: Accessible.RadioButton
                    Accessible.name: label
                    Accessible.checkable: true
                    Accessible.checked: current
                    Accessible.onPressAction: choice.picked(option.value)

                    RectangularShadow {
                        visible: option.current
                        anchors.fill: parent
                        offset.y: 1
                        blur: 2
                        color: Theme.shadow(0.14)
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: option.current ? Theme.surface : "transparent"
                    }
                    Text {
                        id: text
                        anchors.centerIn: parent
                        text: option.label
                        color: option.current ? Theme.textStrong : Theme.textSoft
                        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                    }

                    TapHandler {
                        onTapped: choice.picked(option.value)
                    }
                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }
    }
}
