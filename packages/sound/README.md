# Sound

Sound for applications through PipeWire, and what the shell shows of it:
the package `shapebit-sound`, a shell extension
([extension.qml](volume/extension.qml)).

[volume](volume/) is its QML, the module `qs.sound`: [Audio](volume/Audio.qml),
the default output and input, the microphone and the sound on the bars with
their panels, Settings > Sound, and the sound and media keys, which work on
the lock screen too. [microphone-level](microphone-level) measures how loud
the microphone hears while an application records, for the bar's
microphone; nothing of the sound is kept.
