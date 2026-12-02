// What sound adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/sound.qml, with its
// QML as the module qs.sound beside it: the microphone and the sound on the
// bars, each with its panel, Settings > Sound, and the sound and media keys,
// which work on the lock screen too.
import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.sound

Extension {
    id: sound

    // The player the media keys control: the one playing, or the first.
    readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

    function volume(step: real) {
        if (!Audio.output?.audio)
            return;
        Audio.output.audio.muted = false;
        Audio.output.audio.volume = Math.max(0, Math.min(1, Audio.output.audio.volume + step));
    }

    function mute(node: var) {
        if (node?.audio)
            node.audio.muted = !node.audio.muted;
    }

    name: "sound"
    api: 2
    items: ({
        microphone: { label: "Microphone", component: microphoneButton, panel: microphonePanel,
            icon: "M5.6 4.2a2.4 2.4 0 0 1 4.8 0v3.2a2.4 2.4 0 0 1-4.8 0zM3.4 7.6a4.6 4.6 0 0 0 9.2 0M8 12.2v2",
            place: { bar: "system", align: "end", order: 10 } },
        sound: { label: "Sound", component: soundButton, panel: soundPanel,
            icon: "M10.8 5.9a3 3 0 0 1 0 4.2M12.7 4.2a5.6 5.6 0 0 1 0 7.6M3 6.2h2.2L8.6 3.4v9.2L5.2 9.8H3z",
            place: { bar: "system", align: "end", order: 20 } },
    })
    sections: [
        { id: "sound", name: "Sound", group: "devices", after: "mouse",
          icon: "M10.8 5.9a3 3 0 0 1 0 4.2M12.7 4.2a5.6 5.6 0 0 1 0 7.6M3 6.2h2.2L8.6 3.4v9.2L5.2 9.8H3z", rows: [
            { label: "Output", detail: Audio.output?.description ?? "No device",
              value: `${Math.round((Audio.output?.audio?.volume ?? 0) * 100)}%` },
            { label: "Input", detail: Audio.input?.description ?? "No device",
              value: `${Math.round((Audio.input?.audio?.volume ?? 0) * 100)}%` },
        ] },
    ]
    shortcuts: ({
        "volume-up": { whileLocked: true, run: () => sound.volume(0.05) },
        "volume-down": { whileLocked: true, run: () => sound.volume(-0.05) },
        "mute": { whileLocked: true, run: () => sound.mute(Audio.output) },
        "mute-microphone": { whileLocked: true, run: () => sound.mute(Audio.input) },
        "play": { whileLocked: true, run: () => sound.player?.canTogglePlaying && sound.player.togglePlaying() },
        "next-track": { whileLocked: true, run: () => sound.player?.canGoNext && sound.player.next() },
        "previous-track": { whileLocked: true, run: () => sound.player?.canGoPrevious && sound.player.previous() },
    })

    property Component microphoneButton: Component { MicrophoneButton {} }
    property Component soundButton: Component { SoundButton {} }
    property Component microphonePanel: Component {
        VolumePanel {
            name: "microphone"
            node: Audio.input
            strokes: "M5.6 4.2a2.4 2.4 0 0 1 4.8 0v3.2a2.4 2.4 0 0 1-4.8 0zM3.4 7.6a4.6 4.6 0 0 0 9.2 0M8 12.2v2"
            mutedStroke: "M2.5 2.5l11 11"
        }
    }
    property Component soundPanel: Component {
        VolumePanel {
            name: "sound"
            node: Audio.output
            strokes: "M10.8 5.9a3 3 0 0 1 0 4.2M12.7 4.2a5.6 5.6 0 0 1 0 7.6"
            fills: "M3 6.2h2.2L8.6 3.4v9.2L5.2 9.8H3z"
            mutedStroke: "M10.6 6l4 4M14.6 6l-4 4"
            wavesWhenMuted: false
        }
    }
}
