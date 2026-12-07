// A button on a bar (BarItem.qml): on a band, such as the system bar, a plain
// square that darkens under the pointer and is lit while its panel is open;
// on a bar that floats, such as the dock, a glass tile. The keyboard
// reaches it once the bars have it (Super+B, ShellBar.qml): Space or Enter
// clicks it, and the Menu key or Shift+F10 is the right click. The wheel
// over it and a middle click are shortcuts to what its panel does too, such
// as the volume and muting.
import QtQuick
import QtQuick.Effects
import qs.controls
import qs.services

BarItem {
    id: button

    default property alias content: holder.data
    property bool open
    // A color over the whole button, such as red while recording.
    property color fill: "transparent"
    readonly property bool hovered: hover.hovered
    signal clicked
    signal rightClicked
    signal middleClicked
    // Steps of the wheel, up positive: 1 a notch, less on a touchpad.
    signal scrolled(real steps)
    // Pressed and kept down, and let go after that; no click follows.
    signal held
    signal letGo

    // Wide enough for the widest content shown, such as the input language.
    implicitWidth: Math.max(size, ...holder.children.filter(c => c.visible).map(c => c.width + 12))
    implicitHeight: size
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onMenuPressed: rightClicked()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier) {
            rightClicked();
            event.accepted = true;
        }
    }

    Glass {
        anchors.fill: parent
        visible: button.tile
        lit: button.open
        layer.enabled: hover.hovered
        layer.effect: MultiEffect { brightness: 0.15 }
    }
    Rectangle {
        anchors.fill: parent
        color: button.wallpaperRoles.fill
        visible: !button.tile && button.open
    }
    Rectangle {
        anchors.fill: parent
        color: button.wallpaperRoles.shade
        visible: !button.tile
        opacity: hover.hovered ? 0.14 : 0
    }
    Rectangle {
        anchors.fill: parent
        color: button.fill
    }

    // The content, each piece centered, whatever else is hidden beside it.
    Item {
        id: holder
        anchors.fill: parent
    }
    Component.onCompleted: {
        for (const child of holder.children)
            child.anchors.centerIn = holder;
    }
    FocusRing {
        outset: -1
    }

    TapHandler {
        property bool holding

        longPressThreshold: 0.4
        onTapped: button.clicked()
        onLongPressed: {
            holding = true;
            button.held();
        }
        onPressedChanged: {
            if (!pressed && holding) {
                holding = false;
                button.letGo();
            }
        }
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: button.rightClicked()
    }
    // Pointer only: what it does, its panel does too.
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: button.middleClicked()
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => button.scrolled(event.angleDelta.y / 120)
    }
    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
}
