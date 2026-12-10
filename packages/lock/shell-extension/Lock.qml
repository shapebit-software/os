// The lock screen: locking the session and checking the password to unlock
// it. hypridle locks it when the computer is idle or goes to sleep (Idle.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import ShapeBit.Greeter
import qs.lock
import qs.services

Singleton {
    id: screenLock

    // Kept here: the session lock does not report changes to its own state.
    property bool locked
    // What the system says while unlocking, such as a wrong password or a
    // request for a fingerprint, and whether it is an error.
    property string message
    property bool messageIsError
    readonly property bool checking: pam.active
    property string password
    // "Large text" in the lock screen's accessibility menu.
    property bool largeText

    function lock() {
        message = "";
        locked = true;
    }

    function unlock(password: string) {
        if (pam.active)
            return;
        screenLock.password = password;
        message = "";
        messageIsError = false;
        pam.start();
    }

    // The lock screen's parts (Greeter) at the person's text size and in
    // their accent.
    Binding {
        target: Style
        property: "unit"
        value: Theme.textScale * (screenLock.largeText ? 1.25 : 1)
    }
    Binding {
        target: Style
        property: "accent"
        value: Theme.accent
    }

    // The compositor keeps every screen covered until the shell unlocks.
    WlSessionLock {
        id: session

        locked: screenLock.locked

        WlSessionLockSurface {
            color: Theme.blackout

            LockSurface {
                anchors.fill: parent
            }
        }
    }

    PamContext {
        id: pam

        config: "login"
        onPamMessage: {
            if (responseRequired) {
                respond(screenLock.password);
                screenLock.password = "";
            } else if (!messageIsError) {
                // Such as a request for a fingerprint. An error waits for
                // the end, when the field takes the password again: the
                // stack may still be checking (pam_faildelay).
                screenLock.message = message;
                screenLock.messageIsError = false;
            }
        }
        onCompleted: result => {
            if (result === PamResult.Success) {
                screenLock.locked = false;
            } else {
                screenLock.message = qsTr("Wrong password");
                screenLock.messageIsError = true;
            }
        }
        onError: error => {
            screenLock.message = qsTr("Could not check the password");
            screenLock.messageIsError = true;
        }
    }

    // qs ipc call lock lock; qs ipc call lock isLocked; qs ipc call lock isChecking
    IpcHandler {
        target: "lock"

        function isLocked(): bool {
            return screenLock.locked;
        }

        function isChecking(): bool {
            return screenLock.checking;
        }

        function lock(): void {
            screenLock.lock();
        }
    }
}
