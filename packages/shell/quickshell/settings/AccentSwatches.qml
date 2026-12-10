// The accent colors, and a custom one with its hue, below their row
// (SettingsRow.qml).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.controls
import qs.services

Row {
    id: swatches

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
