// The people who use the computer, for Settings > Users (users.js): each
// a systemd-homed home, read with userdbctl as Settings opens. An
// administrator adds one, makes one an administrator or not, and removes
// one with their home; homed asks for an administrator's password through
// polkit. A new home starts at the least a home has, and shares the disk
// with the others once its owner signs in; with too little room for it,
// none can be added (home-sizes, packages/homes/README.md).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.account
import "users.js" as Logic

Singleton {
    id: users

    // [{ user, name, admin, groups, homed }].
    property var list: []
    readonly property var me: list.find(u => u.user === Account.user) ?? null
    readonly property bool admin: me?.admin ?? false
    readonly property int admins: list.filter(u => u.admin).length
    // The one whose page is open, by user name.
    property string selected
    readonly property var chosen: list.find(u => u.user === selected) ?? null
    // The room there is for a new home, in bytes; 0 for none.
    property real room
    // What the last change said went wrong, or "".
    property string error

    function userName(name: string): string {
        return Logic.userName(name, list.map(u => u.user));
    }

    function read() {
        reader.running = true;
        measurer.running = true;
    }

    function setAdmin(user: var, on: bool) {
        // An empty --member-of= clears the groups; each after it adds one.
        run(["homectl", "update", user.user, "--member-of=", ...Logic.groupsFor(user.groups, on).map(g => `--member-of=${g}`)], {});
    }
    function remove(user: var) {
        run(["homectl", "remove", user.user], {});
    }
    // A new home, of the least a home has (home-sizes' MINIMUM), without
    // systemd-homed's own sharing; homectl reads its password from its
    // environment, not its command line.
    function add(name: string, user: string, admin: bool, password: string) {
        run(["homectl", "create", user, `--real-name=${name}`, ...(admin ? ["--member-of=wheel"] : []),
             `--disk-size=${8 * Logic.gib}`, "--rebalance-weight=off"], { NEWPASSWORD: password });
    }
    // The person's own name; homed takes their password to change the
    // home's record.
    function rename(name: string, password: string) {
        run(["homectl", "update", Account.user, `--real-name=${name}`], { PASSWORD: password });
    }
    signal done(bool ok)

    function run(command: list<string>, environment: var) {
        error = "";
        changer.command = command;
        changer.environment = environment;
        changer.running = true;
    }

    Connections {
        id: opening
        target: Settings

        // As Settings opens, and as this is made with it open, such as after
        // a reload.
        Component.onCompleted: opening.onOpenOnChanged()

        function onOpenOnChanged() {
            if (Settings.openOn)
                users.read();
        }
    }

    Process {
        id: reader

        command: ["userdbctl", "--json=short", "user", "--disposition=regular"]
        stdout: StdioCollector {
            onStreamFinished: users.list = Logic.parse(text)
        }
    }
    Process {
        id: measurer

        command: ["/usr/libexec/shapebit/home-sizes", "room"]
        stdout: StdioCollector {
            onStreamFinished: users.room = Number(text.trim()) || 0
        }
    }
    Process {
        id: changer

        stderr: StdioCollector {
            id: errors
        }
        onRunningChanged: {
            if (running)
                return;
            // homectl says nothing on success; otherwise its first line says why.
            users.error = errors.text.trim().split("\n")[0] ?? "";
            changer.environment = {};
            users.done(users.error === "");
            users.read();
            Account.refresh();
        }
    }
}
