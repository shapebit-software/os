pragma Singleton
import QtQuick
import Quickshell
import qs.downloads
import qs.welcome
import qs.services

// What Welcome installs (Welcome.qml), which its steps read, the shell's own
// and extensions' (Extension.welcome): what they chose, how each goes in the one
// queue (Downloads.qml), and whether any is still to come, failed, or all is
// in. Welcome sets the choices while it is open.
Singleton {
    id: setup

    // Asks NetworkManager whether it reaches the internet: it answers with
    // its connectivity, "uint32 4" when full (isOnline).
    readonly property list<string> onlineQuery: ["gdbus", "call", "--system", "--dest", "org.freedesktop.NetworkManager",
        "--object-path", "/org/freedesktop/NetworkManager", "--method", "org.freedesktop.DBus.Properties.Get",
        "org.freedesktop.NetworkManager", "Connectivity"]

    function isOnline(answer: string): bool {
        return /uint32 4\b/.test(answer);
    }

    // While Welcome is open, which sets them: whether the computer reaches
    // the internet; whether it did not when Welcome opened, which keeps the
    // network's step; and whether it has since, which keeps the steps that
    // need it if the network drops.
    property bool online
    property bool startedOffline
    property bool wasOnline

    // Each choice: { kind, target, name, label, installed }, the label as the
    // install step shows it, `installed` when it is in from before.
    property var choices: []
    // Each, one line on the install step, with how it goes: { label, state,
    // note, percent }, the state "" (not asked yet), "queued", "installing",
    // "done", or "failed".
    readonly property var tasks: choices.map(c => Object.assign({ label: c.label }, progressOf(c)))
    readonly property bool working: tasks.some(t => t.state === "queued" || t.state === "installing")
    readonly property bool failed: tasks.some(t => t.state === "failed")
    readonly property bool ready: tasks.every(t => t.state === "done")

    function keyOf(choice: var): string {
        return `${choice.kind}:${choice.target}`;
    }

    function progressOf(choice: var): var {
        const key = keyOf(choice);
        const job = Downloads.byKey(key);
        if (choice.installed)
            return { state: "done", note: "", percent: 100 };
        if (Downloads.pending.includes(key) || job?.state === "queued")
            return { state: "queued", note: "Waiting", percent: 0 };
        if (!job || job.action !== "install" || job.state === "cancelled")
            return { state: "", note: "Waiting", percent: 0 };
        if (job.state === "running")
            return { state: "installing", note: job.note, percent: job.percent };
        return { state: job.state, note: job.error, percent: job.state === "done" ? 100 : 0 };
    }

    // Everything chosen that is not in or on its way.
    function installAll() {
        for (const choice of choices) {
            if (!["queued", "installing", "done"].includes(progressOf(choice).state))
                Downloads.add(choice.kind, "install", choice.target, choice.name, false);
        }
    }

    // Stops what has not finished; what is in stays.
    function cancelAll() {
        Downloads.cancel(choices.filter(c => ["queued", "installing"].includes(progressOf(c).state)).map(c => keyOf(c)));
    }
}
