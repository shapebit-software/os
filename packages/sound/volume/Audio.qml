// The default sound output and input, with their volume and mute state; the
// other devices to choose from, the applications that play, and the
// devices' profiles (sound.js); and how loud the input hears, while any
// application records from it, for the bar's microphone, or while Settings
// or the microphone's panel shows it (microphone-level). The level is
// measured only then, and nothing of the sound is kept. And the player that
// the media keys and the sound's panel control.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import qs.services
import "sound.js" as Logic

Singleton {
    id: audio

    readonly property PwNode output: Pipewire.defaultAudioSink
    readonly property PwNode input: Pipewire.defaultAudioSource
    // The devices: those that play and those that hear, which are not
    // applications' streams.
    readonly property var outputs: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var inputs: Pipewire.nodes.values.filter(n => n.audio && !n.isSink && !n.isStream)
    // The applications that play now.
    readonly property var streams: Pipewire.nodes.values.filter(n => n.audio && n.isStream && !n.isSink)
    // The streams that record from the input, but the meter's own.
    readonly property var recorders: inputLinks.linkGroups.filter(g => g.source === input && g.target?.name !== "microphone-level")
    readonly property bool recording: recorders.length > 0
    // The player: the one playing, or the first.
    readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    // From 0 to 1, while measured; 0 otherwise.
    property real level
    // How many meters show the level, Settings' and the panel's.
    property int meters
    // The devices with more than one profile (sound.js), read as Settings opens.
    property var profiles: []

    function nameOf(node: PwNode): string {
        return node?.description || node?.nickname || node?.name || "";
    }
    function streamName(node: PwNode): string {
        return Logic.streamName(node?.properties ?? {}, node?.description ?? "");
    }

    // A device's volume up or down by `change`, unmuting it, as the volume
    // keys and the wheel over the bar's button do; and muting it, or not.
    function step(node: PwNode, change: real) {
        if (!node?.audio)
            return;
        node.audio.muted = false;
        node.audio.volume = Math.max(0, Math.min(1, node.audio.volume + change));
    }
    function toggleMute(node: PwNode) {
        if (node?.audio)
            node.audio.muted = !node.audio.muted;
    }

    // The device that plays or hears from now on.
    function setOutput(node: PwNode) {
        Pipewire.preferredDefaultAudioSink = node;
    }
    function setInput(node: PwNode) {
        Pipewire.preferredDefaultAudioSource = node;
    }

    // A meter shows the level, or no longer does.
    function meter(shown: bool) {
        meters = Math.max(0, meters + (shown ? 1 : -1));
    }

    // Reads the devices' profiles again; and sets one, keeping it.
    function readProfiles() {
        dump.running = true;
    }
    function setProfile(device: int, index: int) {
        setter.command = ["pw-cli", "set-param", String(device), "Profile", `{ index: ${index}, save: true }`];
        setter.running = true;
    }

    Connections {
        id: opening
        target: Settings

        // As Settings opens, and as this is made with it open, such as after
        // a reload.
        Component.onCompleted: opening.onOpenOnChanged()

        function onOpenOnChanged() {
            if (Settings.openOn)
                audio.readProfiles();
        }
    }

    Process {
        id: dump

        command: ["pw-dump"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    audio.profiles = Logic.profiles(JSON.parse(text));
                } catch (error) {
                    audio.profiles = [];
                }
            }
        }
    }
    Process {
        id: setter

        onRunningChanged: {
            if (!running)
                dump.running = true;
        }
    }

    // Volume and mute state are only kept current for tracked nodes.
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource, ...audio.streams,
                  ...inputLinks.linkGroups.map(g => g.target)]
    }

    PwNodeLinkTracker {
        id: inputLinks
        node: Pipewire.defaultAudioSource
    }

    Process {
        running: (audio.recording || audio.meters > 0) && !(audio.input?.audio?.muted ?? false)
        command: ["setpriv", "--pdeathsig", "TERM", "/usr/libexec/desktop/microphone-level"]
        stdout: SplitParser {
            onRead: line => audio.level = Number(line) || 0
        }
        onRunningChanged: {
            if (!running)
                audio.level = 0;
        }
    }
}
