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
// Every control here takes the keyboard (Tab) and gives a screen reader the
// row's label as its name and the detail as its description.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.controls
import qs.services

Item {
    id: row

    required property var modelData
    // The gaps' sizes as shown, by their names in Settings.gapSizes.
    readonly property var gapWords: ({ Tight: qsTr("Tight"), Normal: qsTr("Normal"), Wide: qsTr("Wide"), Custom: qsTr("Custom") })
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

        // A value, with a chevron when it opens a page.
        Row {
            id: value

            readonly property bool opens: row.kind === "value" && row.modelData.open !== undefined

            visible: row.kind === "value"
            spacing: 10
            activeFocusOnTab: opens
            Accessible.role: opens ? Accessible.Button : Accessible.StaticText
            Accessible.name: `${row.label}: ${row.modelData.value ?? ""}`
            Accessible.description: row.detail
            Accessible.onPressAction: if (opens) row.modelData.open()
            Keys.onSpacePressed: if (opens) row.modelData.open()
            Keys.onReturnPressed: if (opens) row.modelData.open()

            FocusRing {}

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.value ?? ""
                color: Theme.textBody
                font { family: Theme.font; pixelSize: Theme.fontSize(12) }
            }
            Icon {
                visible: row.kind === "value" && row.modelData.open !== undefined
                anchors.verticalCenter: parent.verticalCenter
                height: 10
                gridWidth: 10
                gridHeight: 10
                strokeWidth: 1.3
                color: Theme.textBody
                strokes: "M3.5 2l3 3-3 3"
            }

            TapHandler {
                enabled: row.modelData.open !== undefined
                onTapped: row.modelData.open()
            }
            HoverHandler {
                enabled: row.modelData.open !== undefined
                cursorShape: Qt.PointingHandCursor
            }
        }

        // Options; custom gaps also have steps smaller or larger.
        Row {
            visible: row.kind === "choice" || row.kind === "gaps"
            spacing: 10

            // Custom gaps: a step smaller or larger.
            Row {
                visible: row.kind === "gaps" && Settings.gaps === "Custom"
                height: 30

                component Step: Rectangle {
                    id: step

                    property string strokes
                    property string name
                    signal clicked

                    width: 26
                    height: 26
                    anchors.verticalCenter: parent.verticalCenter
                    color: stepHover.hovered ? Theme.hover : "transparent"
                    activeFocusOnTab: visible
                    Accessible.role: Accessible.Button
                    Accessible.name: name
                    Accessible.onPressAction: clicked()
                    Keys.onSpacePressed: clicked()
                    Keys.onReturnPressed: clicked()

                    FocusRing {}

                    Icon {
                        anchors.centerIn: parent
                        height: 10
                        gridWidth: 10
                        gridHeight: 10
                        strokeWidth: 1.4
                        color: Theme.textBody
                        strokes: step.strokes
                    }
                    TapHandler {
                        onTapped: step.clicked()
                    }
                    HoverHandler {
                        id: stepHover
                        cursorShape: Qt.PointingHandCursor
                    }
                }

                Step {
                    name: qsTr("Smaller gaps")
                    strokes: "M2 5h6"
                    onClicked: Settings.gapPixels = Math.max(0, Settings.gapPixels - 2)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("%1 px").arg(Settings.gapPixels)
                    color: Theme.textStrong
                    font { family: Theme.mono; pixelSize: Theme.fontSize(11) }
                }
                Step {
                    name: qsTr("Larger gaps")
                    strokes: "M2 5h6M5 2v6"
                    onClicked: Settings.gapPixels = Math.min(32, Settings.gapPixels + 2)
                }
            }
            SettingsChoice {
                anchors.verticalCenter: parent.verticalCenter
                visible: row.kind === "choice" || row.kind === "gaps"
                options: row.kind === "gaps" ? [...Object.keys(Settings.gapSizes), "Custom"].map(k => [row.gapWords[k] ?? k, k])
                    : row.modelData.options ?? []
                selected: row.kind === "gaps" ? Settings.gaps : row.modelData.selected
                name: row.label
                Accessible.description: row.detail
                onPicked: value => row.kind === "gaps" ? Settings.gaps = value : row.modelData.select(value)
            }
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

        // The accent colors, and a custom one with its hue.
        Row {
            id: swatches

            visible: row.kind === "swatches"
            anchors.left: parent.left
            anchors.leftMargin: 4
            topPadding: 4
            bottomPadding: 4
            spacing: 8

            component Swatch: Rectangle {
                id: swatch

                property bool current
                property string name
                signal clicked

                width: 22
                height: 22
                radius: 11
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: name
                Accessible.checkable: true
                Accessible.checked: current
                Accessible.onPressAction: clicked()
                Keys.onSpacePressed: clicked()
                Keys.onReturnPressed: clicked()

                FocusRing {
                    radius: swatch.radius + outset
                    outset: 6
                }

                // The ring around the current color, a white space apart.
                Rectangle {
                    visible: swatch.current
                    anchors.centerIn: parent
                    width: 30
                    height: 30
                    radius: 15
                    z: -1
                    color: Theme.surface
                    border.width: 2
                    border.color: swatch.color
                }
                TapHandler {
                    onTapped: swatch.clicked()
                }
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
            }

            Repeater {
                model: Theme.accents

                Swatch {
                    required property string modelData

                    color: Theme.accentOf(modelData, 0)
                    name: modelData
                    current: Settings.accent === modelData
                    onClicked: Settings.accent = modelData
                }
            }
            Swatch {
                current: Settings.accent === "Custom"
                name: qsTr("Custom")
                color: current ? Theme.accent : Theme.surface
                border.color: current ? "transparent" : Theme.lineStrong
                onClicked: Settings.accent = "Custom"

                Icon {
                    anchors.centerIn: parent
                    height: 12
                    gridWidth: 12
                    gridHeight: 12
                    strokeWidth: 1.6
                    capStyle: ShapePath.RoundCap
                    color: parent.current ? Theme.textOnAccent : Theme.textMuted
                    strokes: "M6 1.5v9M1.5 6h9"
                }
            }

            // The custom hue, along the colors of every hue.
            Item {
                id: hue

                readonly property real value: Settings.accentHue / 359
                readonly property real minimumValue: 0
                readonly property real maximumValue: 1
                readonly property real stepSize: 10 / 359

                function step(by: int) {
                    Settings.accentHue = (Settings.accentHue + by + 360) % 360;
                }

                visible: Settings.accent === "Custom"
                width: 130
                height: 22
                activeFocusOnTab: visible
                Accessible.role: Accessible.Slider
                Accessible.name: qsTr("Custom accent hue")
                Accessible.onIncreaseAction: step(10)
                Accessible.onDecreaseAction: step(-10)
                Keys.onRightPressed: step(10)
                Keys.onLeftPressed: step(-10)

                FocusRing {}

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    // The hues, from red, as a color wheel has them in every
                    // language: not mirrored.
                    x: 6
                    width: 120
                    height: 8
                    radius: 4
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.accentOf("Custom", 0) }
                        GradientStop { position: 0.17; color: Theme.accentOf("Custom", 60) }
                        GradientStop { position: 0.33; color: Theme.accentOf("Custom", 120) }
                        GradientStop { position: 0.5; color: Theme.accentOf("Custom", 180) }
                        GradientStop { position: 0.67; color: Theme.accentOf("Custom", 240) }
                        GradientStop { position: 0.83; color: Theme.accentOf("Custom", 300) }
                        GradientStop { position: 1; color: Theme.accentOf("Custom", 359) }
                    }
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    // On the hues: not mirrored.
                    x: 6 + Settings.accentHue / 359 * 120 - width / 2
                    width: 14
                    height: 14
                    radius: 7
                    color: Theme.accent
                    border.width: 2
                    border.color: Theme.surface
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function pick(x: real) {
                        Settings.accentHue = Math.round(Math.max(0, Math.min(1, (x - 6) / 120)) * 359);
                    }
                    onPressed: mouse => pick(mouse.x)
                    onPositionChanged: mouse => pick(mouse.x)
                }
            }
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
