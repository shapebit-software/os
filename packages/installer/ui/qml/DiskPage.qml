// Choose the disk and confirm that it will be erased: the last page before
// the installation. Disks that cannot be a target are listed with the reason.
import QtQuick
import QtQuick.Layouts
import Installer

Step {
    id: page

    property var selected: null
    // What keeps ShapeBit from installing on this machine, as the backend
    // checks it (backend/engine.rs); empty when nothing does. Secure Boot must
    // be on, for the TPM to keep the disk's key from anything else that starts.
    readonly property string problem: {
        const machine = Backend.capabilities
        if (machine.uefi !== true || machine.tpm2 !== true)
            return qsTr("ShapeBit needs a machine that starts in UEFI mode and has a TPM 2.0.")
        if (machine.setupMode === true)
            return qsTr("Secure Boot has no keys. Restore its factory keys in the computer's firmware settings, then start from this drive again.")
        if (machine.secureBoot !== true)
            return qsTr("Secure Boot is off. Turn it on in the computer's firmware settings, then start from this drive again.")
        return ""
    }
    readonly property bool supported: problem === ""

    function size(disk) {
        const gb = disk.size / 1e9
        return gb >= 1000 ? (gb / 1000).toFixed(gb % 1000 === 0 ? 0 : 1) + " TB" : gb.toFixed(0) + " GB"
    }
    function kind(disk) {
        const transport = disk.transport === "nvme" ? "NVMe" : disk.transport.toUpperCase()
        return (disk.transport === "usb" || disk.removable ? qsTr("External %1") : qsTr("Internal %1")).arg(transport)
    }
    function name(disk) {
        return disk.model || qsTr("Disk")
    }

    objectName: "disk"
    number: 6
    heading: qsTr("Choose a disk")
    contentWidth: 536
    nextText: qsTr("Erase disk and install ShapeBit")
    nextKind: "danger"
    nextEnabled: supported && selected !== null && understood.checked
    // A confirmation covers the disk it was given for.
    onSelectedChanged: understood.checked = false

    Text {
        objectName: "machineProblem"
        visible: !page.supported
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        color: Theme.danger
        font.pixelSize: 13
        text: page.problem
    }

    Panel {
        Layout.fillWidth: true
        implicitHeight: Math.max(disks.implicitHeight + 2, 60)

        Column {
            id: disks
            objectName: "disks"
            // As wide as the list less its margins: not mirrored.
            x: 1
            y: 1
            width: parent.width - 2

            Repeater {
                model: Backend.disks

                ListRow {
                    id: entry
                    required property var modelData
                    width: disks.width
                    implicitHeight: 54
                    leftPadding: 14
                    rightPadding: 14
                    enabled: modelData.eligible
                    // Reachable with Tab; Space chooses.
                    focusPolicy: Qt.StrongFocus
                    chosen: page.selected !== null && page.selected.id === modelData.id
                    onClicked: page.selected = modelData

                    contentItem: RowLayout {
                        spacing: 12
                        Rectangle {
                            implicitWidth: 13
                            implicitHeight: 13
                            radius: 7
                            color: entry.chosen ? Theme.accent : "transparent"
                            border.color: entry.chosen ? Theme.accent : Theme.muted
                            Rectangle {
                                anchors.centerIn: parent
                                visible: entry.chosen
                                width: 5
                                height: 5
                                radius: 3
                                color: Theme.text
                            }
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 3
                            Row {
                                spacing: 9
                                Text {
                                    text: page.name(entry.modelData)
                                    color: Theme.text
                                    font.pixelSize: Theme.body
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    anchors.baseline: parent.children[0].baseline
                                    text: page.kind(entry.modelData)
                                    color: Theme.muted
                                    font.pixelSize: 12
                                }
                            }
                            // The identity the backend erases by, and where the disk is now.
                            Mono {
                                font.pixelSize: 9
                                text: entry.modelData.eligible
                                    ? entry.modelData.id + " · " + entry.modelData.path : qsTranslate("Disks", entry.modelData.reason)
                            }
                        }
                        Mono {
                            text: page.size(entry.modelData)
                            color: Theme.text
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: Backend.disks.length === 0
            text: qsTr("No disks found.")
            color: Theme.faint
            font.pixelSize: 13
        }
    }

    Panel {
        Layout.fillWidth: true
        implicitHeight: confirmation.implicitHeight + 28
        color: "transparent"

        RowLayout {
            id: confirmation
            // As wide as the box less its margins: not mirrored.
            x: 15
            y: 14
            width: parent.width - 30
            spacing: 10

            Check {
                id: understood
                objectName: "understood"
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 1
                enabled: page.selected !== null
            }
            Text {
                Layout.fillWidth: true
                // Names the disk, so that the confirmation is for the right one.
                text: page.selected === null ? qsTr("All data on the disk will be deleted. This can’t be undone.")
                    : qsTr("I understand that all data on %1 (%2) will be deleted. This can’t be undone.")
                        .arg(page.name(page.selected)).arg(page.size(page.selected))
                color: Theme.text
                font.pixelSize: 13
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
                TapHandler {
                    enabled: understood.enabled
                    onTapped: understood.toggle()
                }
            }
        }
    }
    LinkButton {
        Layout.alignment: Qt.AlignRight
        text: qsTr("Look again")
        onClicked: {
            page.selected = null
            Backend.refresh()
        }
    }
}
