// Dictation's button on a bar, which the shell places by its name, "dictation"
// (extension.qml, Extensions.qml), with Settings.quickActions "Buttons"; on the
// dock it can be half size, two to a slot.
//
// While dictating (Dictation.qml), the
// button is filled with the accent and its icon says the state: sound bars that
// follow the voice while listening, a turning arc while it writes the words down,
// red when something is wrong, and then briefly where the words went, a
// check or a clipboard, which pops in; a click stops, a right click discards, or
// with nothing under way, starts a dictation that only copies. It has no tooltip
// of its own, only what the person must know, such as a missing microphone.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services

BarButton {
    id: button

    readonly property bool dictating: Dictation.active || Dictation.result !== null
    readonly property bool hearing: Dictation.listening && !Dictation.quiet
    readonly property bool wrong: Dictation.state === "failed" || Dictation.notice.startsWith("No m") || Dictation.notice.startsWith("Mic")

    fill: wrong ? Theme.dangerFill : dictating ? Theme.accent : "transparent"
    onClicked: Dictation.toggle(false)
    onRightClicked: Dictation.secondary()

    // Dictation's Tidy up shows by this button (TidyPill.qml).
    Connections {
        target: Dictation

        function onPillAsked(screen: string) {
            if (screen === button.screenName && button.visible && button.bar && !Dictation.pillAt)
                Dictation.pillAt = button.bar.place(button);
        }
    }

    Tooltip {
        target: button
        edge: button.bar?.edge ?? "Bottom"
        hovered: button.visible && Dictation.telling
        text: Dictation.status
    }
    SoundBars {
        visible: button.hearing
        listening: Dictation.listening
        writing: Dictation.writing
        level: Dictation.level
        size: button.half ? 12 : 16
        // Narrow enough on a half-size button that it keeps its size.
        spacing: button.half ? 1 : 2
    }
    // Dictation writes the words down: a turning arc.
    Icon {
        id: arc
        visible: Dictation.writing
        height: button.half ? 14 : 18
        // On the button's fill, if any; else on the wallpaper.
        color: button.wrong || button.dictating ? Theme.textOnAccent : button.wallpaperRoles.textStrong
        strokeWidth: 1.8
        strokes: "M8 2.5a5.5 5.5 0 1 1-5.5 5.5"

        RotationAnimation on rotation {
            running: arc.visible
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: Theme.duration(900)
        }
    }
    Icon {
        id: icon

        visible: !button.hearing && !Dictation.writing
        height: button.half ? 14 : 18
        color: button.wallpaperRoles.textStrong
        strokeWidth: 1.5
        strokes: Dictation.icon
    }

    // Where the dictated words went pops in.
    NumberAnimation {
        id: pop

        target: icon
        property: "scale"
        from: 0.4
        to: 1
        duration: Theme.duration(260)
        easing.type: Easing.OutBack
    }
    Connections {
        target: Dictation

        function onResultChanged() {
            if (Dictation.result)
                pop.restart();
        }
    }
}
