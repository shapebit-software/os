// What the account adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/account.qml, with its
// QML as the module qs.account beside it: the system menu on the bars, the
// way into Settings, which cannot be hidden; Settings > Account, with the
// picture and the password; and the session's polkit agent, from the start,
// which asks for an administrator's password.
import QtQuick
import qs.account
import qs.controls
import qs.services

Extension {
    // The polkit agent registers with the shell, before anything asks.
    readonly property bool authorizing: Authorization.asking

    name: "account"
    api: 2
    items: ({
        account: { label: "System menu", component: button, panel: panel, required: true,
            icon: "M1.7 8a6.3 6.3 0 1 0 12.6 0a6.3 6.3 0 1 0-12.6 0zM5.9 6.6a2.1 2.1 0 1 0 4.2 0a2.1 2.1 0 1 0-4.2 0zM4.1 12.8c.8-1.6 2.2-2.4 3.9-2.4s3.1.8 3.9 2.4",
            place: { bar: "system", align: "end", order: 70 } },
    })
    surfaces: [prompt]
    shortcuts: ({ "system": screen => Shell.request("account", screen) })
    provides: ({ "settings-entry": "account" })
    sections: [
        { id: "account", name: "Account", group: "personal", icon: "M5.2 5.6a2.8 2.8 0 1 0 5.6 0a2.8 2.8 0 1 0-5.6 0zM2.6 14.2a5.4 5.4 0 0 1 10.8 0", rows: [
            { label: "Picture", detail: "Shown on the lock screen and in the system menu", kind: "control", control: picture,
              open: () => Extensions.openPage("picture") },
            { label: "Name", detail: "Shown on the lock screen and in the system menu", value: Account.displayName },
            { label: "Password", detail: "Unlocks the session and the home", value: "Change",
              open: () => Extensions.openPage("password") },
        ] },
    ]
    pages: ({
        "picture": { title: "Choose a picture", section: "account", component: picker },
        "password": { title: "Change password", section: "account", component: password },
    })

    property Component button: Component { AccountButton {} }
    property Component panel: Component { AccountPanel { name: "account" } }
    property Component prompt: Component { AuthorizationPrompt {} }
    property Component picture: Component { PictureControl {} }
    property Component password: Component { PasswordPage {} }
    property Component picker: Component {
        ImagePicker {
            onPicked: path => {
                Account.setPicture(path);
                Extensions.openPage("");
            }
        }
    }
}
