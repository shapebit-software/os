// What sound adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/sound.qml, with its
// QML as the module qs.sound beside it: the microphone and the sound on the
// bars, each with its panel, Settings > Sound, and the sound and media keys,
// which work on the lock screen too.
pragma Translator: "sound"
import QtQuick
import qs.services
import qs.sound

Extension {
    id: sound

    name: "sound"
    api: 2
    items: ({
        microphone: { label: qsTr("Microphone"), component: microphoneButton, panel: microphonePanel,
            icon: "M5.6 4.2a2.4 2.4 0 0 1 4.8 0v3.2a2.4 2.4 0 0 1-4.8 0zM3.4 7.6a4.6 4.6 0 0 0 9.2 0M8 12.2v2",
            place: { bar: "system", align: "end", order: 10 } },
        sound: { label: qsTr("Sound"), component: soundButton, panel: soundPanel,
            icon: "M10.8 5.9a3 3 0 0 1 0 4.2M12.7 4.2a5.6 5.6 0 0 1 0 7.6M3 6.2h2.2L8.6 3.4v9.2L5.2 9.8H3z",
            place: { bar: "system", align: "end", order: 20 } },
    })
    sections: [
        { id: "sound", name: qsTr("Sound"), group: "devices", after: "mouse",
          icon: "M10.8 5.9a3 3 0 0 1 0 4.2M12.7 4.2a5.6 5.6 0 0 1 0 7.6M3 6.2h2.2L8.6 3.4v9.2L5.2 9.8H3z", rows: [
            { label: qsTr("Output"), kind: "heading" },
            ...(Audio.outputs.length > 1 ? [{ label: qsTr("Device"), detail: qsTr("What plays the sound"), kind: "select",
              options: Audio.outputs.map(n => [Audio.nameOf(n), n.id]), selected: Audio.output?.id ?? -1,
              select: id => Audio.setOutput(Audio.outputs.find(n => n.id === id)) }] : []),
            { label: qsTr("Volume"), detail: qsTr("%1 · %2%").arg(Audio.nameOf(Audio.output) || qsTr("No device")).arg(Math.round((Audio.output?.audio?.volume ?? 0) * 100)),
              kind: "slider", value: Audio.output?.audio?.volume ?? 0,
              move: v => { if (Audio.output?.audio) Audio.output.audio.volume = v; } },
            { label: qsTr("Input"), kind: "heading" },
            ...(Audio.inputs.length > 1 ? [{ label: qsTr("Device"), detail: qsTr("What hears you"), kind: "select",
              options: Audio.inputs.map(n => [Audio.nameOf(n), n.id]), selected: Audio.input?.id ?? -1,
              select: id => Audio.setInput(Audio.inputs.find(n => n.id === id)) }] : []),
            { label: qsTr("Volume"), detail: qsTr("%1 · %2%").arg(Audio.nameOf(Audio.input) || qsTr("No device")).arg(Math.round((Audio.input?.audio?.volume ?? 0) * 100)),
              kind: "slider", value: Audio.input?.audio?.volume ?? 0,
              move: v => { if (Audio.input?.audio) Audio.input.audio.volume = v; } },
            ...(Audio.input ? [{ label: qsTr("Level"), detail: qsTr("Speak to see how loud it hears you"), kind: "control", control: inputLevel }] : []),
            // How a device with several ways to work, such as HDMI or a
            // headset, works.
            ...(Audio.profiles.length ? [{ label: qsTr("Devices"), kind: "heading" }] : []),
            ...Audio.profiles.map(d => ({ label: d.name, detail: qsTr("How it works"), kind: "select",
              options: d.profiles.map(p => [p.name, p.index]), selected: d.current,
              select: i => Audio.setProfile(d.id, i) })),
        ] },
    ]
    shortcuts: ({
        "volume-up": { whileLocked: true, run: () => Audio.step(Audio.output, 0.05) },
        "volume-down": { whileLocked: true, run: () => Audio.step(Audio.output, -0.05) },
        "mute": { whileLocked: true, run: () => Audio.toggleMute(Audio.output) },
        "mute-microphone": { whileLocked: true, run: () => Audio.toggleMute(Audio.input) },
        "play": { whileLocked: true, run: () => Audio.player?.canTogglePlaying && Audio.player.togglePlaying() },
        "next-track": { whileLocked: true, run: () => Audio.player?.canGoNext && Audio.player.next() },
        "previous-track": { whileLocked: true, run: () => Audio.player?.canGoPrevious && Audio.player.previous() },
    })

    property Component inputLevel: Component { InputLevel {} }
    property Component microphoneButton: Component { MicrophoneButton {} }
    property Component soundButton: Component { SoundButton {} }
    property Component microphonePanel: Component {
        VolumePanel {
            name: "microphone"
            section: "sound"
            hears: true
            node: Audio.input
            devices: Audio.inputs
            choose: node => Audio.setInput(node)
            strokes: "M5.6 4.2a2.4 2.4 0 0 1 4.8 0v3.2a2.4 2.4 0 0 1-4.8 0zM3.4 7.6a4.6 4.6 0 0 0 9.2 0M8 12.2v2"
            mutedStroke: "M2.5 2.5l11 11"
        }
    }
    property Component soundPanel: Component {
        VolumePanel {
            name: "sound"
            section: "sound"
            node: Audio.output
            devices: Audio.outputs
            choose: node => Audio.setOutput(node)
            streams: Audio.streams
            strokes: "M10.8 5.9a3 3 0 0 1 0 4.2M12.7 4.2a5.6 5.6 0 0 1 0 7.6"
            fills: "M3 6.2h2.2L8.6 3.4v9.2L5.2 9.8H3z"
            mutedStroke: "M10.6 6l4 4M14.6 6l-4 4"
            wavesWhenMuted: false

            NowPlaying {}
        }
    }
}
