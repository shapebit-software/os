// Welcome, on each person's first login and from Settings > Account, over
// everything with the screens dimmed: the network, only when the computer was
// offline when it opened, with the network panel's Wi-Fi list (WifiList.qml);
// then, only when online, features' steps (Feature.welcome), such as the
// default browser and the recommended apps, and what can be downloaded beyond
// the OS (Extras.qml), all kept unless turned off. Those steps only choose;
// the next, when anything was chosen, adds it all to the one queue
// (Setup.qml, Downloads.qml), which installs it one after the other, and
// shows how it goes. Back from it cancels; Next waits until all is in. Last, the
// ways around the desktop. Skip all, Escape, or closing ends Welcome, with
// what is installing going on, and it does not open on its own again
// (Settings.welcomed). Closed without having been online, it is offered
// again once online (SetupReminder.qml).
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Wayland
import qs.bar
import qs.controls
import qs.services

PanelWindow {
    id: window

    required property ShellScreen modelData

    readonly property bool here: Settings.welcomeOn === (modelData?.name ?? "")
    // Whether NetworkManager reaches the internet; whether it did not when
    // Welcome opened, which keeps the network step; and whether it has since,
    // which keeps the steps that need it if the network drops.
    property bool online
    property bool startedOffline
    property bool wasOnline
    // Whether the first answer came, before which Welcome waits.
    property bool known
    // The steps that choose, the shell's own and features', in their order,
    // those that show now; then the install step, when anything was chosen,
    // and the ways around the desktop.
    readonly property var ownSteps: [
        { id: "network", order: 0, title: "Connect to the internet", shown: startedOffline,
          text: online ? "You're connected." : "Join a Wi-Fi network to install a browser. You can do it later from the network panel." },
        { id: "extras", order: 30, online: true, title: "Optional downloads", shown: offered.length > 0, choices: extraChoices,
          text: "These run on this computer. Turn off any you don't want, and get them later in Settings > Assistant." },
    ]
    readonly property var choosing: Features.welcome(ownSteps).filter(s => s.shown !== false && (!s.online || wasOnline))
    readonly property var featureSteps: choosing.filter(s => s.component)
    readonly property var allSteps: [...choosing,
        ...(wasOnline && chosen ? [{ id: "install", title: "Installing",
            text: Setup.ready ? "Everything is in." : "Installing what you chose. Back cancels it." }] : []),
        { id: "around", title: "Getting around", text: "A few things to know about the desktop." }]
    readonly property list<string> steps: allSteps.map(s => s.id)
    property int stepIndex
    readonly property var current: allSteps[Math.min(stepIndex, allSteps.length - 1)]
    readonly property string step: current.id
    readonly property bool last: stepIndex >= steps.length - 1

    // The extras offered, fixed when Welcome opens, so that the steps stay the same
    // while they download; and those kept.
    property var offered: []
    property list<string> keptExtras

    // What the steps chose, for the install step (Setup.qml).
    readonly property var extraChoices: offered.filter(e => keptExtras.includes(e.id))
        .map(e => ({ kind: "extra", target: e.id, name: e.name, label: `${e.name} · ${Extras.sizeOf(e)}`,
            installed: Extras.list.find(x => x.id === e.id)?.installed ?? false }))
    readonly property var choices: [].concat(...choosing.map(s => s.choices ?? []))
    readonly property bool chosen: choices.length > 0

    Binding {
        when: window.here
        target: Setup
        property: "choices"
        value: window.choices
    }

    function offer() {
        offered = Extras.writable ? Extras.missing.filter(e => e.welcome !== false) : [];
        // On, unless the computer has too little memory for one.
        keptExtras = offered.filter(e => e.fits !== false).map(e => e.id);
    }

    function back() {
        if (step === "install")
            Setup.cancelAll();
        stepIndex -= 1;
    }

    function finish() {
        Settings.setupPending = !wasOnline;
        Settings.welcomed = true;
        Settings.welcomeOn = "";
    }

    function next() {
        if (last)
            finish();
        else
            stepIndex += 1;
    }

    visible: here && known && Extras.listed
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
        wasOnline = false;
        // The steps choose again from the start, unless what was chosen is
        // still installing.
        if (!Setup.working) {
            for (const s of Features.welcome([]))
                s.reset?.();
            offer();
        }
        connectivity.opening = true;
        connectivity.running = true;
        keys.forceActiveFocus();
    }

    // At login, the list may come after Welcome opens.
    Connections {
        target: Extras

        function onListedChanged() {
            if (window.here)
                window.offer();
        }
    }

    // It opens at login before this window exists.
    Component.onCompleted: opened()
    onHereChanged: opened()
    onStepChanged: {
        Connectivity.scan(step === "network", false);
        if (step === "install")
            Setup.installAll();
    }

    // NetworkManager's view of the internet, now and as the network changes:
    // its connectivity, 4 when full.
    Process {
        id: connectivity

        property bool opening

        command: Connectivity.onlineQuery
        stdout: StdioCollector {
            onStreamFinished: {
                window.online = Connectivity.online(text);
                if (window.online)
                    window.wasOnline = true;
                if (!connectivity.opening)
                    return;
                window.startedOffline = !window.online;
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
                    font { family: Theme.font; pixelSize: 20; weight: Font.DemiBold }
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
                font { family: Theme.font; pixelSize: 13 }
            }

            WifiList {
                visible: window.step === "network" && Networking.wifiEnabled && Connectivity.wifi !== null
                width: parent.width
                listHeight: 240
            }
            Text {
                visible: window.step === "network" && Connectivity.wifi === null
                text: "This computer has no Wi-Fi. Plug in a network cable to connect."
                color: Theme.inkFaint
                font { family: Theme.font; pixelSize: 12 }
            }

            // Features' steps (Feature.welcome).
            Repeater {
                model: window.featureSteps

                Loader {
                    required property var modelData

                    visible: window.step === modelData.id
                    active: visible
                    width: parent.width
                    sourceComponent: modelData.component
                }
            }

            // The extras, each with a switch, on at first if the computer has memory enough.
            Column {
                visible: window.step === "extras"
                width: parent.width
                spacing: 8

                Repeater {
                    model: window.offered

                    Item {
                        id: extraItem

                        required property var modelData
                        readonly property bool on: window.keptExtras.includes(modelData.id)

                        width: parent.width
                        height: extraText.height + 8

                        Column {
                            id: extraText

                            x: 4
                            width: parent.width - 70
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                text: `${extraItem.modelData.name} · ${Extras.sizeOf(extraItem.modelData)}`
                                color: extraItem.on ? Theme.ink : Theme.inkFaint
                                font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: extraItem.modelData.detail
                                color: Theme.inkFaint
                                font { family: Theme.font; pixelSize: 11 }
                            }
                        }
                        Switch {
                            anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                            enabled: !Setup.working
                            on: extraItem.on
                            onToggled: {
                                const id = extraItem.modelData.id;
                                window.keptExtras = extraItem.on ? window.keptExtras.filter(k => k !== id) : [...window.keptExtras, id];
                            }
                        }
                    }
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
                                x: 4
                                width: parent.width * 0.45
                                elide: Text.ElideRight
                                text: task.modelData.label
                                color: Theme.ink
                                font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
                            }
                            Text {
                                id: taskState
                                anchors { right: parent.right; rightMargin: 4 }
                                width: parent.width * 0.5
                                horizontalAlignment: Text.AlignRight
                                wrapMode: Text.Wrap
                                text: ({ "": "Waiting", queued: "Waiting", done: "Done", failed: `Couldn't install: ${task.modelData.note}`,
                                    installing: `${task.modelData.note}${task.modelData.percent > 0 ? ` ${task.modelData.percent}%` : "…"}` })[task.modelData.state]
                                color: task.modelData.state === "failed" ? Theme.danger : Theme.inkFaint
                                font { family: Theme.font; pixelSize: 12 }
                            }
                        }
                        Rectangle {
                            x: 4
                            width: parent.width - 8
                            height: 4
                            radius: 2
                            color: Theme.veil(0.08)

                            Rectangle {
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
                        { keys: "Super", text: "Opens Apps, as does the Apps button on the dock. Drag an app onto a workspace map to open it there." },
                        { keys: "Super+Alt+←/→", text: "Goes to the workspace before or after. Drag a window onto the “+” on the dock for a new one." },
                        { keys: "Super+arrows", text: "Moves between windows; with Shift, the window goes along." },
                        { keys: "Super+/", text: "Shows every keyboard shortcut." },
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
                                font { family: Theme.mono; pixelSize: 11; weight: Font.DemiBold }
                            }
                        }
                        Text {
                            width: parent.width - 128 - 14
                            anchors.verticalCenter: parent.verticalCenter
                            wrapMode: Text.Wrap
                            text: tip.modelData.text
                            color: Theme.inkSoft
                            font { family: Theme.font; pixelSize: 12 }
                        }
                    }
                }
                Text {
                    visible: Setup.working
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: "What you chose is still installing, and it goes on if you close this. Settings > Downloads shows how it goes."
                    color: Theme.inkFaint
                    font { family: Theme.font; pixelSize: 12 }
                }
                Text {
                    visible: Setup.failed && !Setup.working
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: "Some of what you chose couldn't be installed. Go back to try again."
                    color: Theme.danger
                    font { family: Theme.font; pixelSize: 12 }
                }
            }

            // Skip all on the left; back and the step's action on the
            // right.
            Item {
                width: parent.width
                height: 34

                DialogButton {
                    visible: !window.last
                    text: "Skip all"
                    onActivated: window.finish()
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8

                    DialogButton {
                        visible: window.stepIndex > 0
                        text: "Back"
                        onActivated: window.back()
                    }
                    // On the install step, Next waits for all of it, and
                    // tries again what failed.
                    DialogButton {
                        readonly property bool retries: window.step === "install" && Setup.failed && !Setup.working

                        strong: true
                        enabled: retries || window.step !== "install" || Setup.ready
                        opacity: enabled ? 1 : 0.45
                        text: retries ? "Try again" : window.last ? "Done" : "Next"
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
