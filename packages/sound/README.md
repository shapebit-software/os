# Sound

Sound for applications through PipeWire, and what the shell shows of it:
the package `shapebit-sound`, a shell extension
([extension.qml](shell-extension/extension.qml)).

[volume](shell-extension/) is its QML, the module `qs.sound`: [Audio](shell-extension/Audio.qml),
the default output and input and the other devices, the microphone and the
sound on the bars with their panels, where a device is chosen and each
application that plays has its volume; Settings > Sound, with each device's
profile, such as HDMI or a headset's, set through `pw-cli` and read from
`pw-dump` ([sound.js](shell-extension/sound.js)); and the sound and media keys, which
work on the lock screen too. [microphone-level](microphone-level.rs) measures
how loud the microphone hears while an application records, for the bar's
microphone, or while Settings > Sound shows the level; nothing of the sound
is kept.
