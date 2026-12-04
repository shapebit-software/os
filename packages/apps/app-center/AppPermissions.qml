// What an app was allowed, on its page in Settings > Apps (AppPage.qml): what
// the portals asked the person and remembered (permissions.js), such as
// running in the background, the camera, or sharing the screen, each allowed
// or not, which can be changed or forgotten, so that the app asks again; and
// whether it starts at sign-in, which can be stopped.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.controls
import qs.services
import "permissions.js" as Logic

Column {
    id: card

    property string appId
    property var entries: []
    property bool autostart
    // Those whose answer is a plain yes or no, which can be turned around.
    readonly property var answered: ["background", "devices", "location", "screenshot"]
    readonly property string autostartFile: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + `/autostart/${appId}.desktop`

    visible: entries.length > 0 || autostart
    spacing: 8

    onAppIdChanged: read()
    Component.onCompleted: read()

    function read() {
        if (!appId)
            return;
        reader.command = ["sh", "-c", 'flatpak permission-show "$1"; [ -e "$2" ] && echo AUTOSTART; true', "sh", appId, autostartFile];
        reader.running = true;
    }
    function run(command: list<string>) {
        changer.command = command;
        changer.running = true;
    }

    Text {
        text: qsTr("Permissions")
        color: Theme.textStrong
        font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.Medium }
    }

    Rectangle {
        width: card.width
        height: list.height + 2
        color: Theme.surface
        border.color: Theme.line

        Column {
            id: list

            // As wide as the list less its margins: not mirrored.
            x: 1
            y: 1
            width: parent.width - 2

            component Entry: Item {
                id: entry

                property string title
                property string detail
                // Each [label, what it does].
                property var actions: []
                property bool first

                width: list.width
                height: 52

                Rectangle {
                    visible: !entry.first
                    width: parent.width
                    height: 1
                    color: Theme.lineSoft
                }
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 16 - buttons.width - 32

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: entry.title
                        color: Theme.textStrong
                        font { family: Theme.font; pixelSize: Theme.fontSize(13) }
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: entry.detail
                        color: Theme.textMuted
                        font { family: Theme.font; pixelSize: Theme.fontSize(11) }
                    }
                }
                Row {
                    id: buttons

                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    spacing: 18

                    Repeater {
                        model: entry.actions

                        Text {
                            required property var modelData

                            text: modelData[0]
                            color: Theme.accentText
                            font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }

                            Press {
                                name: parent.modelData[0]
                                onActivated: parent.modelData[1]()
                            }
                            HoverHandler {
                                cursorShape: Qt.PointingHandCursor
                            }
                        }
                    }
                }
            }

            Entry {
                visible: card.autostart
                first: true
                title: qsTr("Starts at sign-in")
                detail: qsTr("It asked to, and runs in the background from then on")
                actions: [["Stop", () => card.run(["rm", "-f", "--", card.autostartFile])]]
            }
            Repeater {
                model: card.entries

                Entry {
                    required property var modelData
                    required property int index

                    first: index === 0 && !card.autostart
                    title: qsTranslate("permissions", modelData.name)
                    detail: modelData.allowed ? qsTr("Allowed") : qsTr("Not allowed")
                    actions: [
                        ...(card.answered.includes(modelData.table) ? [[modelData.allowed ? qsTr("Don't allow") : qsTr("Allow"),
                            () => card.run(["flatpak", "permission-set", modelData.table, modelData.object, card.appId,
                                            modelData.allowed ? "no" : "yes"])]] : []),
                        [qsTr("Forget"), () => card.run(["flatpak", "permission-remove", modelData.table, modelData.object, card.appId])],
                    ]
                }
            }
        }
    }

    Process {
        id: reader

        stdout: StdioCollector {
            onStreamFinished: {
                card.entries = Logic.parse(text, card.appId);
                card.autostart = text.split("\n").includes("AUTOSTART");
            }
        }
    }
    Process {
        id: changer

        onRunningChanged: {
            if (!running)
                card.read();
        }
    }
}
