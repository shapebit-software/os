// What the account adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/account.qml, with its
// QML as the module qs.account beside it: the system menu on the bars, the
// way into Settings, which cannot be hidden; Settings > Account, with the
// picture, the name, the password, and the recovery key, which Welcome
// offers too; Settings > Users, for administrators;
// and the session's polkit agent, from the start, which asks for an
// administrator's password.
pragma Translator: "account"
import QtQuick
import qs.account
import qs.controls
import qs.services

Extension {
    // The polkit agent registers with the shell, before anything asks.
    readonly property bool authorizing: Authorization.asking
    // Reads whether there is a recovery key, and reminds of it at sign-in.
    readonly property bool hasRecoveryKey: RecoveryKey.has

    name: "account"
    api: 2
    items: ({
        account: { label: qsTr("System menu"), component: button, panel: panel, required: true,
            icon: "M1.7 8a6.3 6.3 0 1 0 12.6 0a6.3 6.3 0 1 0-12.6 0zM5.9 6.6a2.1 2.1 0 1 0 4.2 0a2.1 2.1 0 1 0-4.2 0zM4.1 12.8c.8-1.6 2.2-2.4 3.9-2.4s3.1.8 3.9 2.4",
            place: { bar: "system", align: "end", order: 70 } },
    })
    surfaces: [prompt]
    shortcuts: ({ "system": screen => Shell.request("account", screen) })
    provides: ({ "settings-entry": "account" })
    sections: [
        { id: "account", name: qsTr("Account"), group: "personal", icon: "M5.2 5.6a2.8 2.8 0 1 0 5.6 0a2.8 2.8 0 1 0-5.6 0zM2.6 14.2a5.4 5.4 0 0 1 10.8 0", rows: [
            { label: qsTr("Picture"), detail: qsTr("Shown on the lock screen and in the system menu"), kind: "control", control: picture,
              open: () => Extensions.openPage("picture") },
            { label: qsTr("Name"), detail: qsTr("%1 · shown on the lock screen and in the system menu").arg(Account.displayName), value: qsTr("Change"),
              open: () => Extensions.openPage("name") },
            { label: qsTr("Password"), detail: qsTr("Unlocks the session and the home"), value: qsTr("Change"),
              open: () => Extensions.openPage("password") },
            { label: qsTr("Recovery key"), value: RecoveryKey.has ? qsTr("Make a new key") : qsTr("Make a key"),
              detail: RecoveryKey.has ? qsTr("Opens your home if you forget your password") : qsTr("None yet: if you forget your password, no one can open your home"),
              open: () => Extensions.openPage("recovery-key") },
        ] },
        // The people who use the computer, for those who administer it; each
        // a home of systemd-homed (Users.qml).
        ...(Users.admin ? [{ id: "users", name: qsTr("Users"), group: "system", after: "updates",
          icon: "M4 5.4a2.2 2.2 0 1 0 4.4 0a2.2 2.2 0 1 0-4.4 0zM1.6 13.4a4.6 4.6 0 0 1 9.2 0M10.6 3.4a2.2 2.2 0 0 1 0 4.2M12.4 9.6a4.6 4.6 0 0 1 2 3.8", rows: [
            ...Users.list.filter(u => u.homed).map(u => ({ label: u.name,
              detail: [u.admin ? "Administrator" : "Standard", u.user === Account.user ? "you" : ""].filter(t => t).join(" · "),
              value: qsTr("Change"), open: () => { Users.selected = u.user; Extensions.openPage("user"); } })),
            Users.room > 0 ? { label: qsTr("Add a user"), detail: qsTr("A home of their own, encrypted with their password"), value: qsTr("Add"),
                open: () => Extensions.openPage("add-user") }
              : { label: qsTr("Add a user"), kind: "info",
                  detail: qsTr("The disk has too little free space for another home") },
        ] }] : []),
    ]
    // After the steps that choose, and before the ways around the desktop.
    welcome: [
        { id: "recovery-key", order: 40, title: qsTr("Make a recovery key"), component: recoveryKey,
          text: qsTr("You can also make it later, in Settings > Account.") },
    ]
    pages: ({
        "picture": { title: qsTr("Choose a picture"), section: "account", component: picker },
        "name": { title: qsTr("Change name"), section: "account", component: namePage },
        "password": { title: qsTr("Change password"), section: "account", component: password },
        "recovery-key": { title: qsTr("Recovery key"), section: "account", component: recoveryKey },
        "add-user": { title: qsTr("Add a user"), section: "users", component: addUser },
        // The one chosen in Users: whether they administer, and removing them.
        "user": { title: Users.chosen?.name ?? qsTr("User"), section: "users", rows: Users.chosen ? [
            Users.chosen.admin && Users.admins === 1
                ? { label: qsTr("Administrator"), kind: "info", detail: qsTr("The computer needs one; make another first") }
                : { label: qsTr("Account type"), kind: "choice", options: [[qsTr("Standard"), false], [qsTr("Administrator"), true]],
                    detail: Users.chosen.admin ? qsTr("Installs the system's updates and changes what is the computer's") : qsTr("Uses the computer"),
                    selected: !!Users.chosen.admin, select: admin => Users.setAdmin(Users.chosen, admin) },
            ...(Users.chosen.user === Account.user ? [] : [removing
                ? { label: qsTr("Delete %1's home").arg(Users.chosen.name), kind: "button", action: qsTr("Delete"),
                    detail: qsTr("Their files, apps, and settings go for good; this cannot be undone"),
                    run: () => { removing = false; Users.remove(Users.chosen); Extensions.openSection("users"); } }
                : { label: qsTr("Remove"), kind: "button", action: qsTr("Remove"),
                    detail: qsTr("Removes them and their home, with all their files"),
                    run: () => removing = true }]),
            ...(Users.error ? [{ label: qsTr("It did not work"), kind: "info", detail: Users.error }] : []),
        ] : [] },
    })
    // Removing asks again; going elsewhere forgets it.
    property bool removing
    readonly property string selectedUser: Users.selected
    onSelectedUserChanged: removing = false

    property Component button: Component { AccountButton {} }
    property Component panel: Component { AccountPanel { name: "account" } }
    property Component prompt: Component { AuthorizationPrompt {} }
    property Component picture: Component { PictureControl {} }
    property Component recoveryKey: Component { RecoveryKeyPage {} }
    property Component password: Component { PasswordPage {} }
    property Component namePage: Component { NamePage {} }
    property Component addUser: Component { AddUserPage {} }
    property Component picker: Component {
        ImagePicker {
            onPicked: path => {
                Account.setPicture(path);
                Extensions.openPage("");
            }
        }
    }
}
