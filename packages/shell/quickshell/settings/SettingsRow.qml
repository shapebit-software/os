// One setting in Settings: its label and detail, and its control, at the
// right or, for the accent colors, the shell's layout, and an extension's
// wide control, below them.
//
// A row is { label, detail, kind } and what its kind needs:
//   value       { value, open() if it leads to a page }
//   choice      { options, selected, select(value) }; options as in SettingsChoice
//   select      { options, selected, select(value) }; options as [label, value]
//   toggle      { on, toggle() }
//   slider      { value, move(value) }, the value from 0 to 1
//   swatches    the accent colors
//   gaps        the space between windows
//   shell       the bars' layout (ShellEditor)
//   control     { control }: an extension's control at the right, a
//               Component that takes the row as `row`
//   wide        { control }: the same, below the labels, as wide as the row
//   info        nothing beside the text
//   button      { action, run() }: a button that does it
//   heading     a group's name over the rows that follow, which the search
//               leaves out
//
// A row of a setting that can be set back to its default also has
// { changed, reset() }: while it differs, a Reset link beside its label.
//
// The value, the gaps, and the accent colors are components of their own
// (SettingsValue, SettingsGaps, AccentSwatches), made only for their kind.
//
// Every control here takes the keyboard (Tab) and gives a screen reader the
// row's label as its name and the detail as its description.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services

Item {
    id: row

    required property var modelData
    readonly property string kind: modelData.kind ?? "value"
    readonly property bool wide: ["swatches", "shell", "wide"].includes(kind)
    readonly property bool heading: kind === "heading"
    readonly property string label: modelData.label ?? ""
    readonly property string detail: modelData.detail ?? ""

    implicitHeight: heading ? 34 : Math.max(56, (wide ? labels.height + below.height + 12 : Math.max(labels.height, control.height)) + 24)

    Rectangle {
        visible: row.heading
        anchors.fill: parent
        color: Theme.surfaceSunken
    }

    Column {
        id: labels

        anchors.left: parent.left
        anchors.leftMargin: 16
        y: row.wide ? 12 : (row.height - height) / 2
        width: row.width - 32 - (row.wide ? 0 : control.width + 16)
        spacing: 3

        Row {
            width: parent.width
            spacing: 8

            Text {
                width: Math.min(implicitWidth, parent.width - (reset.visible ? reset.width + parent.spacing : 0))
                elide: Text.ElideRight
                text: row.label
                color: row.heading ? Theme.textMuted : Theme.textStrong
                font { family: Theme.font; pixelSize: Theme.fontSize(row.heading ? 11 : 13); weight: row.heading ? Font.DemiBold : Font.Medium }
                Accessible.role: row.heading ? Accessible.Heading : Accessible.StaticText
            }
            // Back to the default, while the setting differs from it.
            Text {
                id: reset

                visible: (row.modelData.changed ?? false) && row.modelData.reset !== undefined
                text: qsTr("Reset")
                color: resetHover.hovered ? Theme.textStrong : Theme.accentText
                font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                activeFocusOnTab: visible
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Reset %1").arg(row.label)
                Accessible.onPressAction: row.modelData.reset()
                Keys.onSpacePressed: row.modelData.reset()
                Keys.onReturnPressed: row.modelData.reset()

                FocusRing {}
                TapHandler {
                    onTapped: row.modelData.reset()
                }
                HoverHandler {
                    id: resetHover
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
        Text {
            visible: !row.heading
            width: parent.width
            wrapMode: Text.Wrap
            text: row.detail
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }
    }

    // The control at the right.
    Item {
        id: control

        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        visible: !row.wide
        // As large as the control shown.
        width: Math.max(0, ...children.filter(c => c.visible).map(c => c.width))
        height: Math.max(0, ...children.filter(c => c.visible).map(c => c.height))

        Loader {
            active: row.kind === "value"
            visible: active
            sourceComponent: SettingsValue {
                setting: row.modelData
            }
        }

        Loader {
            active: row.kind === "gaps"
            visible: active
            sourceComponent: SettingsGaps {
                setting: row.modelData
            }
        }

        SettingsChoice {
            visible: row.kind === "choice"
            options: row.modelData.options ?? []
            selected: row.modelData.selected
            name: row.label
            Accessible.description: row.detail
            onPicked: value => row.modelData.select(value)
        }

        SettingsSelect {
            visible: row.kind === "select"
            options: row.modelData.options ?? []
            selected: row.modelData.selected
            name: row.label
            Accessible.description: row.detail
            onPicked: value => row.modelData.select(value)
        }

        Slider {
            visible: row.kind === "slider"
            width: 180
            name: row.label
            Accessible.description: row.detail
            value: row.modelData.value ?? 0
            onMoved: value => row.modelData.move(value)
        }

        // An extension's control: its component, which takes the row as `row`.
        Loader {
            active: row.kind === "control"
            visible: active
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: row.modelData.control ?? null
            onLoaded: item.row = Qt.binding(() => row.modelData)
        }

        DialogButton {
            visible: row.kind === "button"
            text: row.modelData.action ?? ""
            Accessible.description: row.label
            onActivated: row.modelData.run()
        }

        Switch {
            visible: row.kind === "toggle"
            on: row.modelData.on ?? false
            name: row.label
            Accessible.description: row.detail
            offColor: Theme.lineStrong
            onToggled: row.modelData.toggle()
        }
    }

    // The control below the labels.
    Item {
        id: below

        anchors.left: parent.left
        anchors.leftMargin: 16
        y: labels.y + labels.height + 12
        visible: row.wide
        width: row.width - 32
        height: row.kind === "swatches" ? swatches.height
            : row.kind === "shell" ? shellEditor.height
            : row.kind === "wide" ? wide.height : 0

        Loader {
            id: swatches

            active: row.kind === "swatches"
            visible: active
            anchors.left: parent.left
            anchors.leftMargin: 4
            sourceComponent: AccentSwatches {}
        }

        ShellEditor {
            id: shellEditor
            visible: row.kind === "shell"
            width: parent.width
        }

        // An extension's wide control, which takes the row as `row`.
        Loader {
            id: wide

            active: row.kind === "wide"
            visible: active
            width: parent.width
            sourceComponent: row.modelData.control ?? null
            onLoaded: item.row = Qt.binding(() => row.modelData)
        }
    }
}
