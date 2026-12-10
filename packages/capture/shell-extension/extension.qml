// What capture adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/capture.qml, with its QML
// as the module qs.capture beside it: the capture overlay, which also picks
// what to share; its button on the bars and in the hot corner; Print; the
// portals' screenshots and screen sharing; and banners held back while the
// screen is shared.
pragma Translator: "capture"
import QtQuick
import Quickshell
import qs.capture
import qs.services

Extension {
    readonly property string icon: "M2.5 5.5v-3h3M10.5 2.5h3v3M13.5 10.5v3h-3M5.5 13.5h-3v-3M5.8 8a2.2 2.2 0 1 0 4.4 0a2.2 2.2 0 1 0-4.4 0z"

    // The overlay on the screen named, unless it is open already.
    function begin(name: string) {
        const screen = Quickshell.screens.find(s => s.name === name);
        if (screen && !Capture.stage)
            Capture.begin(screen);
    }

    // Print opens the overlay for a screenshot; with Alt, on the focused
    // window; with Super, on the whole screen; with Shift, for a recording of
    // the kind last chosen, the screen to begin with, or stops the one going on.
    function shortcut(name: string, screen: string) {
        if (name === "capture-record" && Capture.recording) {
            Capture.stop();
            return;
        }
        if (Capture.stage)
            return;
        if (name !== "capture-record")
            Capture.kind = "Shot";
        else if (!Capture.record)
            Capture.kind = "Screen";
        if (name === "capture-window")
            Capture.mode = "Window";
        else if (name === "capture-screen")
            Capture.mode = "Screen";
        begin(screen);
    }

    name: "capture"
    api: 2
    surfaces: [overlay]
    shortcuts: ({
        "capture": screen => shortcut("capture", screen),
        "capture-window": screen => shortcut("capture-window", screen),
        "capture-screen": screen => shortcut("capture-screen", screen),
        "capture-record": screen => shortcut("capture-record", screen),
    })
    items: ({ capture: { label: qsTr("Capture"), icon: icon, component: barButton, tap: screen => begin(screen),
        place: { bar: "dock", align: "end", order: 10, size: "half" } } })
    activity: Capture.recording ? [{ kind: "recording", elapsed: Capture.elapsed, stop: () => Capture.stop() }] : []
    quiet: SharePicker.sharing
    portals: ({ screenshot: Capture, screencast: SharePicker })
    sections: [
        // What the capture toolbar sets, and where screenshots go.
        { id: "capture", name: qsTr("Screenshots & Recording"), group: "desktop", after: "notifications",
          icon: "M1.8 4.6h2.6l1.2-1.8h4.8l1.2 1.8h2.6v8.6H1.8zM5.4 8.6a2.6 2.6 0 1 0 5.2 0a2.6 2.6 0 1 0-5.2 0z", rows: [
            { label: qsTr("Screenshots"), kind: "heading" },
            { label: qsTr("Save to"), detail: Capture.screenshots, kind: "select",
              options: [[qsTr("Screenshots in Pictures"), "Screenshots"], [qsTr("Pictures"), "Pictures"], [qsTr("Downloads"), "Downloads"]],
              selected: CaptureSettings.screenshotFolder, select: f => CaptureSettings.screenshotFolder = f },
            { label: qsTr("Also copy"), detail: qsTr("A saved screenshot is in the clipboard too, to paste at once"), kind: "toggle",
              on: CaptureSettings.alsoCopy, toggle: () => CaptureSettings.alsoCopy = !CaptureSettings.alsoCopy },
            { label: qsTr("Mark up first"), detail: qsTr("Draw arrows, boxes, and text on it before it is saved"), kind: "toggle",
              on: CaptureSettings.markup, toggle: () => CaptureSettings.markup = !CaptureSettings.markup },
            { label: qsTr("Recordings"), kind: "heading" },
            { label: qsTr("Microphone in screen recordings"), detail: qsTr("Your voice over what the screen shows"), kind: "toggle",
              on: CaptureSettings.microphone, toggle: () => CaptureSettings.microphone = !CaptureSettings.microphone },
            ...(Capture.hasCamera ? [
                { label: qsTr("Camera in screen recordings"), detail: qsTr("You, in a bubble in a corner"), kind: "toggle",
                  on: CaptureSettings.bubble, toggle: () => CaptureSettings.bubble = !CaptureSettings.bubble },
                { label: qsTr("Microphone in camera recordings"), detail: qsTr("Sound with the camera's picture"), kind: "toggle",
                  on: CaptureSettings.cameraMicrophone, toggle: () => CaptureSettings.cameraMicrophone = !CaptureSettings.cameraMicrophone },
            ] : []),
            { label: qsTr("Skip silence"), detail: qsTr("Voice and camera recordings lose their silences once they end"), kind: "toggle",
              on: CaptureSettings.skipSilence, toggle: () => CaptureSettings.skipSilence = !CaptureSettings.skipSilence },
            { label: qsTr("Sharing"), kind: "heading" },
            { label: qsTr("Remember what is shared"), detail: qsTr("An app may share the same screen or window again without asking"), kind: "toggle",
              on: CaptureSettings.shareRemember, toggle: () => CaptureSettings.shareRemember = !CaptureSettings.shareRemember },
        ] },
    ]

    property Component overlay: Component { CaptureOverlay {} }
    property Component barButton: Component { CaptureBarButton {} }
}
