// A page of Settings to add a person: their name, the user name they sign
// in with, whether they administer the computer, and their first password,
// twice. Their home is encrypted with it, and takes the room on the disk
// that updates do not need (Users.qml).
import QtQuick
import qs.account
import qs.controls
import qs.services

Column {
    id: page

    property bool busy
    property string message
    property bool admin
    // The user name, made from the name until it is typed over.
    property bool userTyped
    readonly property bool ready: name.text.trim() !== "" && user.text !== "" && password.text !== ""
        && repeated.text !== "" && !busy

    function submit() {
        if (password.text !== repeated.text) {
            message = qsTr("The passwords differ");
            return;
        }
        busy = true;
        message = "";
        Users.add(name.text.trim(), user.text, admin, password.text);
    }

    spacing: 14
    onVisibleChanged: {
        for (const field of [name, user, password, repeated])
            field.text = "";
        userTyped = false;
        admin = false;
        message = "";
        if (visible)
            name.forceActiveFocus();
    }

    Connections {
        target: Users

        function onDone(ok: bool) {
            if (!page.busy)
                return;
            page.busy = false;
            password.text = "";
            repeated.text = "";
            if (ok)
                Extensions.openSection("users");
            else
                page.message = Users.error.startsWith("Password too weak: ") ? qsTr("Too weak: %1").arg(Users.error.slice(19)) : Users.error;
        }
    }

    Text {
        width: 320
        wrapMode: Text.Wrap
        text: qsTr("Their home will have %1, encrypted with their password.").arg(Users.size(Users.room))
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }
    AccountField {
        id: name
        busy: page.busy
        placeholder: qsTr("Name, such as Anna Nowak")
        next: user
        onTextChanged: {
            if (!page.userTyped)
                user.text = Users.userName(text);
        }
    }
    AccountField {
        id: user
        busy: page.busy
        placeholder: qsTr("User name, to sign in with")
        next: password
        onTextChanged: page.userTyped = text !== Users.userName(name.text)
    }
    SettingsChoice {
        options: ["Standard", "Administrator"]
        selected: page.admin ? "Administrator" : "Standard"
        onPicked: value => page.admin = value === "Administrator"
    }
    AccountField {
        id: password
        password: true
        busy: page.busy
        placeholder: qsTr("Their password")
        next: repeated
    }
    AccountField {
        id: repeated
        password: true
        busy: page.busy
        placeholder: qsTr("Their password again")
        onDone: {
            if (page.ready)
                page.submit();
        }
    }
    Text {
        height: 16
        text: page.busy ? "Adding…" : page.message
        color: Theme.dangerInk
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }
    DialogButton {
        strong: true
        text: qsTr("Add")
        opacity: page.ready ? 1 : 0.5
        onActivated: {
            if (page.ready)
                page.submit();
        }
    }
}
