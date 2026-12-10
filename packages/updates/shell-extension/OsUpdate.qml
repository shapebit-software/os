// System updates, which the OS image's os-update downloads and stages in the
// background: the running system's version, and the state that os-update
// writes to /run/shapebit/os-update/status.json: "checking", "current", "skipped" (a
// metered connection), "ready" with the version staged, "back" when the
// previous release starts next, or "failed"; and whether a previous release
// is there to go back to, which Go back starts (shapebit-os-rollback.service, which
// asks for an administrator). A new
// version, once ready, is announced once; the next restart or shutdown
// installs it. Check now (Settings > Updates, extension.qml) starts shapebit-os-update@now.service,
// which the image's polkit rule lets the person at the computer start.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.account
import qs.clock

Singleton {
    id: update

    // The running build (Account.qml).
    readonly property string version: Account.version
    // The version last announced, so each is announced once, kept in
    // ~/.config/shapebit/updates.json (SettingsFile.qml).
    property alias announced: kept.announced
    readonly property var status: {
        try {
            return JSON.parse(statusFile.text() || "{}");
        } catch (e) {
            return {};
        }
    }
    readonly property string state: status.state ?? ""
    readonly property bool ready: state === "ready"
    readonly property bool checking: state === "checking" || starter.running
    // The release before this one, which stays installed.
    readonly property bool previous: (status.previous ?? false) && state !== "back"

    // A version as people read it: "30 October 2026 · e0920a".
    function describe(version: string): string {
        const match = /^(\d{4})(\d{2})(\d{2})_([0-9a-f]+)$/.exec(version);
        if (!match)
            return version;
        const date = new Date(Number(match[1]), Number(match[2]) - 1, Number(match[3]));
        const pattern = Time.regionShown === "US" ? "MMMM d, yyyy" : "d MMMM yyyy";
        return `${Qt.formatDate(date, pattern)} · ${match[4]}`;
    }

    // What Settings > Updates says about the state.
    readonly property string stateText: {
        const checked = status.checked ? Qt.formatDateTime(new Date(status.checked), Time.timePattern) : "";
        switch (state) {
        case "checking":
            return qsTr("Checking for updates…");
        case "current":
            return checked ? qsTr("Up to date · checked %1").arg(checked) : qsTr("Up to date");
        case "skipped":
            return checked ? qsTr("Not checked on a metered connection · checked %1").arg(checked) : qsTr("Not checked on a metered connection");
        case "ready":
            return qsTr("%1 is ready · restart to install it").arg(describe(status.version));
        case "back":
            return qsTr("The previous release starts at the next restart");
        case "failed":
            return qsTr("The last check failed: %1").arg(status.error || qsTr("unknown error"));
        default:
            return qsTr("Checks automatically every few hours");
        }
    }

    function checkNow() {
        starter.running = true;
    }
    function goBack() {
        rollback.running = true;
    }

    // Announces a version once.
    onReadyChanged: {
        if (!ready || update.announced === status.version)
            return;
        update.announced = status.version;
        announcer.command = ["gdbus", "call", "--session", "--dest", "org.freedesktop.Notifications",
            "--object-path", "/org/freedesktop/Notifications", "--method", "org.freedesktop.Notifications.Notify",
            qsTr("System update"), "0", "system-software-update", qsTr("Update ready"),
            qsTr("%1 installs when you restart or shut down.").arg(describe(status.version)), "[]", "{}", "0"];
        announcer.running = true;
    }

    Process {
        id: starter
        command: ["systemctl", "start", "--no-block", "shapebit-os-update@now.service"]
    }
    Process {
        id: announcer
    }
    Process {
        id: rollback
        command: ["systemctl", "start", "--no-block", "shapebit-os-rollback.service"]
    }
    FileView {
        id: statusFile
        path: "/run/shapebit/os-update/status.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
    SettingsFile {
        name: "updates"

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: kept

            property string announced
        }
    }
}
