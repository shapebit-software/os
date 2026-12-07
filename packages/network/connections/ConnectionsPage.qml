// A page of Settings for the Wi-Fi networks or the Bluetooth devices, as the
// network panel lists them (Connectivity.qml), each with what can be done:
// joining a network, a secured one with its password typed in its row,
// disconnecting or forgetting it, and marking it metered, as a phone's
// hotspot, so that updates wait; pairing, connecting, disconnecting, or
// forgetting a device. While it shows, the computer looks for more.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Networking
import qs.controls
import qs.services

Column {
    id: page

    // "wifi" or "bluetooth".
    property string kind
    // The network whose password is being typed, and the networks as they
    // were then, so that the rows hold still while it is typed.
    property string typing
    property var held: []
    readonly property var entries: kind === "wifi" ? (typing ? held : Connectivity.networks) : Connectivity.devices

    spacing: 22

    // Its kind and whether it shows change apart, in either order.
    onVisibleChanged: Qt.callLater(look)
    onKindChanged: Qt.callLater(look)

    function look() {
        typing = "";
        Connectivity.scan(visible && kind === "wifi", visible && kind === "bluetooth");
        if (visible && kind === "wifi")
            Connectivity.readSaved();
    }

    function networkDetail(network: WifiNetwork): string {
        const outcome = Connectivity.joins[network.name];
        if (outcome?.busy || network.state === NetworkState.Connecting) // qmllint disable unresolved-type
            return "Connecting…";
        if (outcome?.error)
            return outcome.error;
        const metered = Connectivity.metered(network) ? " · metered: updates wait" : "";
        if (network.connected)
            return "Connected" + metered;
        if (network.known)
            return "Saved" + metered;
        return [WifiSecurityType.Open, WifiSecurityType.Owe].includes(network.security) ? "Open" : "Secured"; // qmllint disable unresolved-type
    }

    function deviceDetail(device: var): string {
        const outcome = Connectivity.pairs[device.dbusPath];
        return outcome?.busy || device.pairing ? "Pairing…"
            : outcome?.error ?? (device.connected ? (device.batteryAvailable
                ? `Connected · ${Math.round(device.battery * 100)}%` : "Connected")
                : device.paired ? "Paired" : "Nearby");
    }

    // The actions of an entry, by label, each what it does.
    function actions(entry: var): var {
        if (kind === "wifi") {
            return [
                ...(entry.connected ? [[qsTr("Disconnect"), () => entry.disconnect()]]
                    : [[qsTr("Join"), () => join(entry)]]),
                ...(entry.known && Connectivity.saved[entry.name] ? [[Connectivity.metered(entry) ? qsTr("Unmark metered") : qsTr("Mark metered"),
                    () => Connectivity.setMetered(entry, !Connectivity.metered(entry))]] : []),
                ...(entry.known ? [[qsTr("Forget"), () => entry.forget()]] : []),
            ];
        }
        return [
            ...(entry.paired ? [[entry.connected ? "Disconnect" : "Connect", () => Connectivity.use(entry)],
                ["Forget", () => entry.forget()]] : [["Pair", () => Connectivity.use(entry)]]),
        ];
    }

    function join(network: WifiNetwork) {
        if (Connectivity.needsPassword(network)) {
            held = Connectivity.networks;
            typing = typing === network.name ? "" : network.name;
        } else {
            Connectivity.join(network, "");
        }
    }

    SettingsList {
        Repeater {
            model: page.entries

            Column {
                id: entry

                required property var modelData
                required property int index
                readonly property bool typingHere: page.kind === "wifi" && page.typing === modelData.name
                readonly property string detail: page.kind === "wifi" ? page.networkDetail(modelData) : page.deviceDetail(modelData)

                width: parent?.width ?? 0

                Item {
                    width: parent.width
                    height: 52

                    Rectangle {
                        visible: entry.index > 0
                        width: parent.width
                        height: 1
                        color: Theme.lineSoft
                    }
                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 16 - actions.width - 32

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: entry.modelData.name
                            color: Theme.textStrong
                            font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: entry.modelData.connected ? Font.Medium : Font.Normal }
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            elide: Text.ElideRight
                            text: entry.detail
                            color: (page.kind === "wifi" ? Connectivity.joins[entry.modelData.name]
                                : Connectivity.pairs[entry.modelData.dbusPath])?.error !== undefined ? Theme.dangerInk : Theme.textMuted
                            font { family: Theme.font; pixelSize: Theme.fontSize(11) }
                        }
                    }
                    Row {
                        id: actions

                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 18

                        Repeater {
                            model: page.actions(entry.modelData)

                            Text {
                                required property var modelData

                                text: modelData[0]
                                color: modelData[0] === "Forget" ? Theme.dangerInk : Theme.accentText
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

                // The password, typed in the row; Enter joins, Escape
                // folds it.
                Item {
                    visible: entry.typingHere
                    width: parent.width
                    height: 48

                    SettingsField {
                        id: password

                        function submit() {
                            if (!text)
                                return;
                            Connectivity.join(entry.modelData, text);
                            page.typing = "";
                        }

                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(320, parent.width - 120)
                        hint: qsTr("Password")
                        secret: true
                        onAccepted: submit()
                        onEscaped: page.typing = ""
                    }
                    SettingsLink {
                        anchors.left: parent.left
                        anchors.leftMargin: Math.min(320, parent.width - 120) + 32
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Join")
                        opacity: password.text ? 1 : 0.45
                        onTapped: password.submit()
                    }
                    onVisibleChanged: {
                        if (visible) {
                            password.text = "";
                            password.forceActiveFocus();
                        }
                    }
                }
            }
        }

        Text {
            visible: page.entries.length === 0
            width: parent?.width ?? 0
            padding: 16
            text: page.kind === "wifi" ? qsTr("Looking for networks…") : qsTr("Looking for devices…")
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }
    }
}
