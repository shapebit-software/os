// Live captions (Settings > Accessibility): what the computer plays, written
// down on this computer by dictation's speech model, Parakeet, an extra
// (packages/dictation), and shown in a band above the bottom of the primary
// screen. The speakers' sound, as pw-record captures the default output,
// goes to the speech service (dictate-engine --connect), which writes each
// phrase down when it ends; the band keeps the last two, and goes after a
// while without speech. Nothing is kept. While captions run, dictation waits
// for the service, which writes down one recording at a time. It takes no
// input.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.accessibility

PanelWindow {
    id: captions

    required property ShellScreen modelData
    readonly property bool primary: modelData.name === Shell.primaryScreen
    property var lines: []

    screen: modelData
    visible: primary && AccessibilitySettings.liveCaptions && (lines.length > 0 || !model.exists)
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "captions"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { bottom: true; left: true; right: true }
    // Clear of the bars at the bottom, with the band at the top.
    implicitHeight: band.height + Shell.depthAt("Bottom") + 24
    mask: Region {}

    // Parakeet, downloaded in Settings > Extras.
    FileView {
        id: model

        readonly property bool exists: loaded
        path: "/var/lib/extras/parakeet/tokens.txt"
        printErrors: false
        watchChanges: true
    }

    Process {
        running: captions.primary && AccessibilitySettings.liveCaptions && model.exists
        command: ["sh", "-c", "pw-record --rate 16000 --channels 1 --format s16 --raw -P '{ stream.capture.sink = true }' - "
            + "| /usr/libexec/desktop/dictate-engine --connect \"$XDG_RUNTIME_DIR/speech-model.sock\""]
        stdout: SplitParser {
            onRead: line => {
                let said = null;
                try {
                    said = JSON.parse(line).final ?? null;
                } catch (error) {
                    return;
                }
                if (!said)
                    return;
                captions.lines = [...captions.lines, said].slice(-2);
                quiet.restart();
            }
        }
        onRunningChanged: if (!running)
            captions.lines = []
    }

    Timer {
        id: quiet

        interval: 8000
        onTriggered: captions.lines = []
    }

    Rectangle {
        id: band

        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(captions.width - 48, text.implicitWidth + 40)
        height: text.implicitHeight + 24
        radius: Theme.rounded ? 9 : 0
        color: Theme.hud(0.86)

        Text {
            id: text

            anchors.centerIn: parent
            width: Math.min(implicitWidth, captions.width - 88)
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            text: model.exists ? captions.lines.join("\n") : qsTr("Live captions need the speech model, in Settings > Extras")
            color: Theme.textOnDark
            font { family: Theme.font; pixelSize: Theme.fontSize(20); weight: Font.Medium }
            Accessible.role: Accessible.StaticText
        }
    }
}
