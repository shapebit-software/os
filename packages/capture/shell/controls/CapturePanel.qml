// The capture panel at the bottom of the overlay (CaptureWindow.qml), in one
// row of icons: for screenshots and screen recordings, what to pick (a
// selection, a window, or the screen); what to capture (a screenshot, a
// screen recording, the voice, or the camera), which stays in the middle of
// the screen, the kind chosen being the capture button, red for a recording;
// and the options of the kind chosen: for screenshots, Edit, which opens them
// for markup before they are saved (CaptureSettings.markup); for screen
// recordings, the timer, its seconds in a badge, Mic, which records the
// microphone (CaptureSettings.microphone), and Camera bubble
// (CaptureSettings.bubble); for the voice, Skip silence
// (CaptureSettings.skipSilence); for the camera, the timer, Camera bubble,
// which shows it round, Mic (CaptureSettings.cameraMicrophone), and Skip
// silence. A second click on the kind chosen captures.
//
// When an application shares the screen (SharePicker.qml), it picks what to
// share: the kinds are not there, the capture button is the Share button
// instead, and the only option is Remember, which lets the application share
// it again without asking (CaptureSettings.shareRemember). What it picks is
// the screen's, and so it stays as it is in every language: not mirrored.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.controls
import qs.services
import "../icons.js" as Icons
import qs.capture

CaptureBar {
    id: panel

    required property CaptureWindow window
    readonly property var kinds: [
        { kind: "Shot", tip: qsTr("Screenshot"), strokes: Icons.camera },
        { kind: "Screen", tip: qsTr("Screen recording"), strokes: Icons.video },
        { kind: "Voice", tip: qsTr("Voice recording"), strokes: Icons.microphone },
        { kind: "Camera", tip: qsTr("Camera recording"), strokes: Icons.webcam },
    ]

    visible: !window.marking
    // The kinds stay in the middle of the screen, whatever is on either side
    // of them.
    pivot: window.sharing ? null : kindsRow

    // What to pick: the chosen one raised in white.
    CaptureChoice {
        visible: panel.window.picks
        tip: qsTr("Selection")
        on: Capture.mode === "Area"
        strokes: "M3.5 7V3.5H7M13 3.5h3.5V7M16.5 13v3.5H13M7 16.5H3.5V13"
        onActivated: panel.window.pickWhat("Area")
    }
    CaptureChoice {
        visible: panel.window.picks
        tip: qsTr("Window")
        on: Capture.mode === "Window"
        strokes: "M2.75 4.25h14.5v11.5H2.75zM2.75 7.5h14.5"
        onActivated: panel.window.pickWhat("Window")
    }
    CaptureChoice {
        visible: panel.window.picks
        tip: qsTr("Screen")
        on: Capture.mode === "Screen"
        strokes: "M2.75 3.75h14.5v9.5H2.75zM7 16.25h6M10 13.25v3"
        onActivated: panel.window.pickWhat("Screen")
    }

    CaptureDivider {
        visible: panel.window.picks
    }

    // What to capture; while an application asks for a screenshot, only that.
    Row {
        id: kindsRow

        visible: !panel.window.sharing
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Repeater {
            model: panel.kinds

            Kind {}
        }
    }

    // Share, muted until there is something to share.
    Rectangle {
        id: shareButton

        visible: panel.window.sharing
        width: 136
        height: 52
        radius: 14
        color: panel.window.ready ? Theme.accent : Theme.paneDisabled
        scale: shareTap.pressed ? 0.96 : 1
        activeFocusOnTab: visible && panel.window.ready
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Share")
        Accessible.onPressAction: panel.window.capture()
        Keys.onSpacePressed: panel.window.capture()
        Keys.onReturnPressed: panel.window.capture()

        Behavior on color { ColorAnimation { duration: Theme.duration(160) } }
        Behavior on scale { NumberAnimation { duration: Theme.duration(90) } }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.surface
            opacity: shareHover.hovered && panel.window.ready ? 0.12 : 0
        }
        Row {
            anchors.centerIn: parent
            spacing: 8

            // A screen with an arrow up.
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                gridWidth: 20
                gridHeight: 20
                strokeWidth: 1.6
                capStyle: ShapePath.RoundCap
                color: Theme.textOnDark
                strokes: "M2.75 3.75h14.5v9.5H2.75zM7 16.25h6M10 13.25v3M10 11V6M7.75 8.25 10 6l2.25 2.25"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Share")
                color: Theme.textOnDark
                font { family: Theme.font; pixelSize: Theme.fontSize(14); weight: Font.DemiBold }
            }
        }
        TapHandler {
            id: shareTap
            onTapped: panel.window.capture()
        }
        HoverHandler {
            id: shareHover
            cursorShape: panel.window.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
        }
    }

    CaptureDivider {}

    // The options of the kind chosen: markup before saving for screenshots;
    // the timer (none, 3 seconds, or 10) for screen and camera recordings;
    // the microphone, and the camera bubble, for screen recordings; Skip
    // silence for voice and camera recordings, with the camera only with its
    // microphone; Remember when sharing.
    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        CaptureOption {
            visible: !panel.window.sharing && (Capture.kind === "Screen" || Capture.kind === "Camera")
            badge: Capture.delay ? `${Capture.delay}` : ""
            tip: qsTr("Timer")
            on: Capture.delay > 0
            strokes: "M4.5 11a5.5 5.5 0 1 0 11 0a5.5 5.5 0 1 0-11 0zM10 8v3l2 1.5M8 2.75h4"
            onActivated: Capture.delay = Capture.delay === 0 ? 3 : Capture.delay === 3 ? 10 : 0
        }
        CaptureOption {
            visible: !panel.window.sharing && Capture.kind === "Shot"
            tip: qsTr("Edit before saving")
            on: CaptureSettings.markup
            strokes: "M9 4.25H5.25a1.5 1.5 0 0 0-1.5 1.5v9a1.5 1.5 0 0 0 1.5 1.5h9a1.5 1.5 0 0 0 1.5-1.5V11M14 3.5l2.5 2.5L10 12.5H7.5V10z"
            onActivated: CaptureSettings.markup = !CaptureSettings.markup
        }
        CaptureOption {
            visible: !panel.window.sharing && Capture.kind === "Screen"
            tip: qsTr("Record the microphone")
            on: CaptureSettings.microphone
            strokes: Icons.microphone
            onActivated: CaptureSettings.microphone = !CaptureSettings.microphone
        }
        CaptureOption {
            visible: !panel.window.sharing && (Capture.kind === "Screen" || Capture.kind === "Camera") && Capture.hasCamera
            tip: qsTr("Show the camera in a bubble")
            on: CaptureSettings.bubble
            strokes: "M2.75 3.75h14.5v10.5H2.75zM11 11a2.25 2.25 0 1 0 4.5 0a2.25 2.25 0 1 0-4.5 0zM7 17.25h6"
            onActivated: CaptureSettings.bubble = !CaptureSettings.bubble
        }
        CaptureOption {
            visible: !panel.window.sharing && Capture.kind === "Camera"
            tip: qsTr("Record the microphone")
            on: CaptureSettings.cameraMicrophone
            strokes: Icons.microphone
            onActivated: CaptureSettings.cameraMicrophone = !CaptureSettings.cameraMicrophone
        }
        CaptureOption {
            visible: !panel.window.sharing && (Capture.kind === "Voice" || Capture.kind === "Camera")
            enabled: Capture.kind === "Voice" || CaptureSettings.cameraMicrophone
            opacity: enabled ? 1 : 0.4
            tip: qsTr("Skip silence")
            on: CaptureSettings.skipSilence && enabled
            strokes: "M3 8.5v3M5.5 6v8M8 8v4M12 8v4M14.5 5v10M17 8.5v3"
            onActivated: CaptureSettings.skipSilence = !CaptureSettings.skipSilence
        }
        CaptureOption {
            visible: panel.window.sharing
            tip: qsTr("Let the app share it again without asking")
            on: CaptureSettings.shareRemember
            strokes: "M3.5 10a6.5 6.5 0 1 0 1.9-4.6M3.25 3v3.25H6.5M10 6.5V10l2.5 1.5"
            onActivated: CaptureSettings.shareRemember = !CaptureSettings.shareRemember
        }
    }

    // What to capture: an icon, named by its tooltip. The chosen one is the
    // capture button, with the same icon, in the accent for a screenshot and
    // red for a recording, muted until there is something to capture; a click
    // on it captures, and on another kind chooses that one.
    component Kind: Rectangle {
        id: kind

        required property var modelData
        readonly property bool on: Capture.kind === modelData.kind
        readonly property bool live: on && panel.window.ready

        function activate() {
            if (on)
                panel.window.capture();
            else
                Capture.kind = modelData.kind;
        }

        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Keys.onSpacePressed: activate()
        Keys.onReturnPressed: activate()
        Accessible.onPressAction: activate()
        Accessible.name: !live ? modelData.tip : Capture.record ? qsTr("Start recording") : qsTr("Take screenshot")
        Accessible.checkable: true
        Accessible.checked: on

        anchors.verticalCenter: parent?.verticalCenter
        width: 52
        height: 52
        radius: 12
        enabled: !panel.window.portal || modelData.kind === "Shot"
        opacity: enabled ? 1 : 0.35
        color: !on ? Theme.veil(kindHover.hovered ? 0.05 : 0)
            : !panel.window.ready ? Theme.paneDisabled
            : Capture.record ? Theme.record : Theme.accent
        scale: on && kindTap.pressed ? 0.94 : 1

        Behavior on color { ColorAnimation { duration: Theme.duration(160) } }
        Behavior on scale { NumberAnimation { duration: Theme.duration(90) } }

        FocusRing {
            radius: kind.radius + outset
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.surface
            opacity: kind.live && kindHover.hovered ? 0.12 : 0
        }
        Icon {
            anchors.centerIn: parent
            height: 20
            gridWidth: 20
            gridHeight: 20
            strokeWidth: kind.on ? 1.6 : 1.5
            capStyle: ShapePath.RoundCap
            color: kind.on ? Theme.surface : Theme.inkSoft
            strokes: kind.modelData.strokes
        }

        TapHandler {
            id: kindTap
            enabled: kind.enabled
            onTapped: kind.activate()
        }
        HoverHandler {
            id: kindHover
            cursorShape: kind.on && !panel.window.ready ? Qt.ArrowCursor : Qt.PointingHandCursor
        }
        Tooltip {
            target: kind
            edge: "Bottom"
            text: !kind.live ? kind.modelData.tip : Capture.record ? qsTr("Start recording") : qsTr("Take screenshot")
            hovered: kindHover.hovered && kind.enabled
        }
    }
}
