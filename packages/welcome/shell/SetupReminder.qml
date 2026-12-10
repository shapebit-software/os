// Once, the first time the computer is online after Welcome closed without
// having been (WelcomeSettings.setupPending): a notification that the browser and
// apps are still to choose. Opening it opens Welcome, online at the browser
// step; dismissing it ends it.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.notifications
import qs.welcome
import qs.services

Singleton {
    id: reminder

    readonly property bool waiting: WelcomeSettings.setupPending && WelcomeSettings.welcomeOn === ""

    Timer {
        interval: 10000
        repeat: true
        triggeredOnStart: true
        running: reminder.waiting
        onTriggered: check.running = true
    }

    Process {
        id: check

        command: Setup.onlineQuery
        stdout: StdioCollector {
            onStreamFinished: {
                if (!reminder.waiting || !Setup.isOnline(text))
                    return;
                WelcomeSettings.setupPending = false;
                Notifications.post(qsTr("Welcome"), "system-software-install", qsTr("Finish setting up"),
                    qsTr("Now that you're online, choose a browser and apps."), "welcome", false);
            }
        }
    }
}
