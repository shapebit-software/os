// Welcome, on each person's first login and from Settings > Account, over
// everything with the screens dimmed: extensions' steps (Extension.welcome), such
// as the network's, only when the computer was offline when it opened, then,
// only when online, the default browser and the recommended apps; and what
// can be downloaded beyond
// the OS (Extras.qml), all kept unless turned off. Those steps only choose;
// the next, when anything was chosen, adds it all to the one queue
// (Setup.qml, Downloads.qml), which installs it one after the other, and
// shows how it goes. Back from it cancels; Next waits until all is in. Last, the
// ways around the desktop. Skip all, Escape, or closing ends Welcome, with
// what is installing going on, and it does not open on its own again
// (WelcomeSettings.welcomed). Closed without having been online, it is offered
// again once online (SetupReminder.qml).
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.controls
import qs.downloads
import qs.welcome
import qs.services

PanelWindow {
    id: window

    required property ShellScreen modelData

    readonly property bool here: WelcomeSettings.welcomeOn === (modelData?.name ?? "")
    // Whether NetworkManager reaches the internet, and the rest of what
    // Setup.qml keeps while Welcome is open.
    readonly property bool online: Setup.online
    readonly property bool startedOffline: Setup.startedOffline
    readonly property bool wasOnline: Setup.wasOnline
    // Whether the first answer came, before which Welcome waits.
    property bool known
    // The steps that choose, extensions' (Extension.welcome), in their order,
    // those that show now; then the install step, when anything was chosen,
    // and the ways around the desktop.
    readonly property var choosing: Extensions.welcome([]).filter(s => s.shown !== false && (!s.online || wasOnline))
    readonly property var extensionSteps: choosing.filter(s => s.component)
    readonly property var allSteps: [...choosing,
        ...(wasOnline && chosen ? [{ id: "install", title: qsTr("Installing"),
            text: Setup.ready ? qsTr("Everything is in.") : qsTr("Installing what you chose. Back cancels it.") }] : []),
        { id: "around", title: qsTr("Getting around"), text: qsTr("A few things to know about the desktop.") }]
    readonly property list<string> steps: allSteps.map(s => s.id)
    property int stepIndex
    readonly property var current: allSteps[Math.min(stepIndex, allSteps.length - 1)]
    readonly property string step: current.id
    readonly property bool last: stepIndex >= steps.length - 1

    // What the steps chose, for the install step (Setup.qml).
    readonly property var choices: [].concat(...choosing.map(s => s.choices ?? []))
    readonly property bool chosen: choices.length > 0

    Binding {
        when: window.here
        target: Setup
        property: "choices"
        value: window.choices
    }

    function back() {
        if (step === "install")
            Setup.cancelAll();
        stepIndex -= 1;
    }

    function finish() {
        WelcomeSettings.setupPending = !wasOnline;
        WelcomeSettings.welcomed = true;
        WelcomeSettings.welcomeOn = "";
    }

    function next() {
        if (last)
            finish();
        else
            stepIndex += 1;
    }

    visible: here && known && !Extensions.welcome([]).some(s => s.waiting)
    screen: modelData
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "welcome"
    WlrLayershell.keyboardFocus: here ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    // From the first step, once NetworkManager has said whether it is online.
    function opened() {
        if (!here)
            return;
        stepIndex = 0;
        known = false;
        Setup.wasOnline = false;
        // The steps choose again from the start, unless what was chosen is
        // still installing.
        if (!Setup.working) {
            for (const s of Extensions.welcome([]))
                s.reset?.();
        }
        connectivity.opening = true;
        connectivity.running = true;
        keys.forceActiveFocus();
    }

    // It opens at login before this window exists.
    Component.onCompleted: opened()
    onHereChanged: opened()
    onStepChanged: {
        if (step === "install")
            Setup.installAll();
    }

    // NetworkManager's view of the internet, now and as the network changes:
    // its connectivity, 4 when full.
    Process {
        id: connectivity

        property bool opening

        command: Setup.onlineQuery
        stdout: StdioCollector {
            onStreamFinished: {
                Setup.online = Setup.isOnline(text);
                if (Setup.online)
                    Setup.wasOnline = true;
                if (!connectivity.opening)
                    return;
                Setup.startedOffline = !Setup.online;
                window.known = true;
                connectivity.opening = false;
            }
        }
    }
    Timer {
        interval: 3000
        repeat: true
        running: window.here
        onTriggered: connectivity.running = true
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim(0.45)
    }

    Item {
        id: keys

        focus: true
        Keys.onEscapePressed: window.finish()
    }

    PopoverFrame {
        anchors.centerIn: parent
        padding: 28

        // Clicks on Welcome stay in it.
        // Pointer only: it only keeps clicks in Welcome.
        TapHandler {}

        Column {
            width: 520
            spacing: 18

            // The title, and where it is among the steps.
            Item {
                width: parent.width
                height: title.height

                Text {
                    id: title
                    text: window.current.title
                    color: Theme.ink
                    font { family: Theme.font; pixelSize: Theme.fontSize(20); weight: Font.DemiBold }
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6

                    Repeater {
                        model: window.steps.length

                        Rectangle {
                            required property int index
                            width: 7
                            height: 7
                            radius: 3.5
                            color: index === window.stepIndex ? Theme.accent : Theme.veil(0.15)
                        }
                    }
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: window.current.text
                color: Theme.inkSoft
                font { family: Theme.font; pixelSize: Theme.fontSize(13) }
            }

            // Extensions' steps (Extension.welcome).
            Repeater {
                model: window.extensionSteps

                Loader {
                    required property var modelData

                    visible: window.step === modelData.id
                    active: visible
                    width: parent.width
                    sourceComponent: modelData.component
                }
            }

            // What was chosen, each with how it goes.
            Column {
                visible: window.step === "install"
                width: parent.width
                spacing: 8

                Repeater {
                    model: Setup.tasks

                    Column {
                        id: task

                        required property var modelData

                        width: parent.width
                        spacing: 4

                        Item {
                            width: parent.width
                            height: Math.max(taskName.height, taskState.height)

                            Text {
                                id: taskName
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                width: parent.width * 0.45
                                elide: Text.ElideRight
                                text: task.modelData.label
                                color: Theme.ink
                                font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.Medium }
                            }
                            Text {
                                id: taskState
                                anchors { right: parent.right; rightMargin: 4 }
                                width: parent.width * 0.5
                                horizontalAlignment: Text.AlignRight
                                wrapMode: Text.Wrap
                                text: ({ "": qsTr("Waiting"), queued: qsTr("Waiting"), done: qsTr("Done"),
                                    failed: qsTr("Couldn't install: %1").arg(task.modelData.note),
                                    installing: `${task.modelData.note}${task.modelData.percent > 0 ? ` ${task.modelData.percent}%` : "…"}` })[task.modelData.state]
                                color: task.modelData.state === "failed" ? Theme.danger : Theme.inkFaint
                                font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                            }
                        }
                        Rectangle {
                            // As wide as the task less its margins: not mirrored.
                            x: 4
                            width: parent.width - 8
                            height: 4
                            radius: 2
                            color: Theme.veil(0.08)

                            Rectangle {
                                // From the start: the right in a language written right to left.
                                anchors.left: parent.left
                                width: parent.width * (task.modelData.state === "done" ? 1 : task.modelData.percent / 100)
                                height: parent.height
                                radius: 2
                                color: task.modelData.state === "failed" ? Theme.danger : Theme.accent
                            }
                        }
                    }
                }
            }

            // The ways around the desktop.
            Column {
                visible: window.step === "around"
                width: parent.width
                spacing: 10

                Repeater {
                    model: [
                        { keys: "Super", text: qsTr("Opens Apps, as does the Apps button on the dock. Drag an app onto a workspace map to open it there.") },
                        { keys: "Super+Alt+←/→", text: qsTr("Goes to the workspace before or after. Drag a window onto the “+” on the dock for a new one.") },
                        { keys: "Super+arrows", text: qsTr("Moves between windows; with Shift, the window goes along.") },
                        { keys: "Super+/", text: qsTr("Shows every keyboard shortcut.") },
                    ]

                    Row {
                        id: tip

                        required property var modelData

                        width: parent.width
                        spacing: 14

                        Rectangle {
                            width: 128
                            height: 28
                            radius: Theme.rounded ? 6 : 0
                            color: Theme.veil(0.06)

                            Text {
                                anchors.centerIn: parent
                                text: tip.modelData.keys
                                color: Theme.ink
                                font { family: Theme.mono; pixelSize: Theme.fontSize(11); weight: Font.DemiBold }
                            }
                        }
                        Text {
                            width: parent.width - 128 - 14
                            anchors.verticalCenter: parent.verticalCenter
                            wrapMode: Text.Wrap
                            text: tip.modelData.text
                            color: Theme.inkSoft
                            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                        }
                    }
                }
                Text {
                    visible: Setup.working
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: qsTr("What you chose is still installing, and it goes on if you close this. Settings > Downloads shows how it goes.")
                    color: Theme.inkFaint
                    font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                }
                Text {
                    visible: Setup.failed && !Setup.working
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: qsTr("Some of what you chose couldn't be installed. Go back to try again.")
                    color: Theme.danger
                    font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                }
            }

            // Skip all on the left; back and the step's action on the
            // right.
            Item {
                width: parent.width
                height: 34

                DialogButton {
                    visible: !window.last
                    text: qsTr("Skip all")
                    onActivated: window.finish()
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8

                    DialogButton {
                        visible: window.stepIndex > 0
                        text: qsTr("Back")
                        onActivated: window.back()
                    }
                    // On the install step, Next waits for all of it, and
                    // tries again what failed.
                    DialogButton {
                        readonly property bool retries: window.step === "install" && Setup.failed && !Setup.working

                        strong: true
                        enabled: retries || window.step !== "install" || Setup.ready
                        opacity: enabled ? 1 : 0.45
                        text: retries ? qsTr("Try again") : window.last ? qsTr("Done") : qsTr("Next")
                        onActivated: {
                            if (retries)
                                Setup.installAll();
                            else
                                window.next();
                        }
                    }
                }
            }
        }
    }
}
