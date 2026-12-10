// The screen's flash, for a window's bell and a new notification, with
// Settings > Accessibility > Flash the screen (Accessibility.alert): a white
// veil over everything that fades at once; with Reduce motion, a moment
// without the fade. It takes no input.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.accessibility

PanelWindow {
    id: flash

    required property ShellScreen modelData

    screen: modelData
    visible: veil.opacity > 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "flash"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region {}

    Rectangle {
        id: veil

        anchors.fill: parent
        color: Theme.textOnAccent
        opacity: 0
    }

    SequentialAnimation {
        id: fade

        NumberAnimation { target: veil; property: "opacity"; to: 0.55; duration: Theme.duration(40) }
        PauseAnimation { duration: Settings.reduceMotion ? 120 : 0 }
        NumberAnimation { target: veil; property: "opacity"; to: 0; duration: Theme.duration(260) }
    }

    Connections {
        target: Accessibility

        function onFlashed() {
            fade.restart();
        }
    }
}
