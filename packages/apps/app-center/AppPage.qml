// A page of Settings for one app (Apps.shown): what it is, what it may reach,
// what its notifications do, and installing or removing it. Removing asks first, and keeps the app's data
// unless told otherwise. Its screenshots come from Flathub when this opens.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.controls
import qs.services
import qs.notifications

Column {
    id: page

    readonly property var app: Apps.shown
    readonly property var mine: Apps.byId(app.id ?? "")
    readonly property var work: Apps.work[app.id ?? ""] ?? null
    readonly property bool busy: work !== null && !work.error
    // Whether it is asking before removing, and what about the app's data.
    property bool confirming
    property bool deleteData

    spacing: 18

    // It may open asking, from a Remove elsewhere; Settings makes it as it
    // shows it (extension.qml).
    function opened() {
        confirming = visible && app.confirming === true;
        deleteData = false;
    }

    onVisibleChanged: opened()
    Component.onCompleted: opened()
    // It has gone: there is nothing more to do here.
    onMineChanged: {
        if (!mine)
            confirming = false;
    }

    Item {
        width: page.width
        height: 56

        IconImage {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 56
            asynchronous: true
            source: page.app.icon ? `file://${page.app.icon}`
                : Quickshell.iconPath(page.app.id ?? "", "application-x-executable")
        }
        Column {
            anchors.left: parent.left
            anchors.leftMargin: 72
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 72 - actions.width - 16
            spacing: 3

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: page.app.name ?? ""
                color: Theme.textStrong
                font { family: Theme.font; pixelSize: Theme.fontSize(16); weight: Font.DemiBold }
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: page.app.summary ?? ""
                color: Theme.textBody
                font { family: Theme.font; pixelSize: Theme.fontSize(12) }
            }
            Text {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideRight
                text: [page.app.developer, page.app.verified ? "Verified" : "", page.mine?.version, page.mine?.size].filter(t => t).join(" · ")
                color: Theme.textMuted
                font { family: Theme.font; pixelSize: Theme.fontSize(11) }
            }
        }
        Row {
            id: actions

            anchors { right: parent.right; verticalCenter: parent.verticalCenter }

            Text {
                visible: page.busy
                text: page.busy ? `${page.work.note}…` : ""
                color: Theme.textMuted
                font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
            }
            Text {
                visible: !page.busy && (page.app.builtIn === true || (page.mine !== null && !page.mine.removable))
                text: page.app.builtIn ? qsTr("Built in") : qsTr("For everyone")
                color: Theme.textMuted
                font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
            }
            DialogButton {
                visible: !page.busy && page.mine !== null && page.mine.removable && !page.confirming
                text: qsTr("Remove")
                onActivated: page.confirming = true
            }
            DialogButton {
                visible: !page.busy && page.mine === null && Apps.listed && Apps.installedError === ""
                strong: true
                text: qsTr("Install")
                onActivated: Apps.install(page.app.id)
            }
        }
    }

    Text {
        visible: page.work?.error !== undefined
        width: page.width
        wrapMode: Text.Wrap
        text: (page.work?.action === "remove" ? qsTr("Couldn't remove it: %1") : qsTr("Couldn't install it: %1"))
            .arg(page.work?.error ?? "")
        color: Theme.dangerInk
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }

    // Asking before removing.
    Rectangle {
        visible: page.confirming && !page.busy && page.mine !== null
        width: page.width
        height: asking.height + 28
        color: Theme.surface
        border.color: Theme.line

        Column {
            id: asking

            // As wide as the box less its margins: not mirrored.
            x: 16
            y: 14
            width: parent.width - 32
            spacing: 12

            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: qsTr("Remove %1?").arg(page.app.name ?? qsTr("this app"))
                    + (page.mine?.browser ? " It's your default browser, so links won't open until you choose another." : "")
                color: Theme.textStrong
                font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.Medium }
            }
            Item {
                width: parent.width
                height: 34

                Switch {
                    id: dataSwitch
                    anchors.verticalCenter: parent.verticalCenter
                    on: page.deleteData
                    offColor: Theme.lineStrong
                    onToggled: page.deleteData = !page.deleteData
                }
                Text {
                    anchors { left: dataSwitch.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    text: qsTr("Also delete its data and settings")
                    color: Theme.textBody
                    font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8

                    DialogButton {
                        text: qsTr("Cancel")
                        onActivated: page.confirming = false
                    }
                    DialogButton {
                        strong: true
                        text: qsTr("Remove")
                        onActivated: {
                            Apps.remove(page.app.id, page.deleteData);
                            page.confirming = false;
                            page.deleteData = false;
                        }
                    }
                }
            }
        }
    }

    // The screenshots.
    Flickable {
        visible: (page.app.screenshots?.length ?? 0) > 0
        width: page.width
        height: 220
        contentWidth: shots.width
        clip: true

        Row {
            id: shots

            spacing: 10

            Repeater {
                model: page.visible ? page.app.screenshots ?? [] : []

                Image {
                    required property string modelData

                    height: 220
                    width: status === Image.Ready ? implicitWidth * height / implicitHeight : 340
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    sourceSize.height: 440
                    source: modelData
                }
            }
        }
    }

    Text {
        visible: text !== ""
        width: page.width
        wrapMode: Text.Wrap
        text: page.app.description ?? ""
        rightPadding: Math.max(0, page.width - 720)
        color: Theme.textStrong
        lineHeight: 1.2
        font { family: Theme.font; pixelSize: Theme.fontSize(13) }
    }

    // What it may reach, and where it comes from.
    Rectangle {
        visible: !page.app.builtIn
        width: page.width
        height: facts.height + 2
        color: Theme.surface
        border.color: Theme.line

        Column {
            id: facts

            // As wide as the list less its margins: not mirrored.
            x: 1
            y: 1
            width: parent.width - 2

            Repeater {
                model: [
                    [qsTr("Can reach"), page.shownPermissions()],
                    ...(page.app.license ? [[qsTr("License"), page.app.license]] : []),
                    ...(page.app.homepage ? [[qsTr("Website"), page.app.homepage]] : []),
                ]

                Item {
                    id: fact

                    required property var modelData
                    required property int index

                    width: facts.width
                    height: value.height + 24

                    Rectangle {
                        visible: fact.index > 0
                        width: parent.width
                        height: 1
                        color: Theme.lineSoft
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        y: 12
                        text: fact.modelData[0]
                        color: Theme.textStrong
                        font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.Medium }
                    }
                    Text {
                        id: value

                        anchors.left: parent.left
                        anchors.leftMargin: 120
                        y: 12
                        width: parent.width - 120 - 16
                        wrapMode: Text.Wrap
                        text: fact.modelData[1]
                        color: Theme.textBody
                        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                    }
                }
            }
        }
    }

    // What its notifications do, as in Settings > Notifications.
    Rectangle {
        visible: page.mine !== null || page.app.builtIn === true
        width: page.width
        height: 58
        color: Theme.surface
        border.color: Theme.line

        Column {
            anchors.left: parent.left
            anchors.leftMargin: 17
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3

            Text {
                text: qsTr("Notifications")
                color: Theme.textStrong
                font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.Medium }
            }
            Text {
                text: qsTr("Banners, only the notifications' panel, or none")
                color: Theme.textMuted
                font { family: Theme.font; pixelSize: Theme.fontSize(11) }
            }
        }
        SettingsChoice {
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            options: Notifications.modes
            selected: Notifications.modeOf(page.app.id ?? "")
            onPicked: mode => Notifications.setMode(page.app.id, mode, page.app.name ?? "")
        }
    }

    // What it was allowed, and whether it starts at sign-in.
    AppPermissions {
        visible: page.mine !== null && (entries.length > 0 || autostart)
        width: page.width
        appId: page.mine !== null ? page.app.id ?? "" : ""
    }

    function shownPermissions(): string {
        const permissions = app.permissions;
        if (permissions === undefined)
            return qsTr("Checking…");
        if (permissions === null)
            return qsTr("Couldn't be checked");
        return permissions.length ? permissions.join(", ") : qsTr("Nothing beyond its own window");
    }
}
