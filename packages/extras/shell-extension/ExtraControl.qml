// An extra's control in a row of Settings (SettingsRow.qml's "control"): its
// state, how its download goes, and Download, Remove, or Try again.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services

Row {
    id: extra

    // The Settings row, { extra }, the extra as Extras.list has it.
    property var row: null
    readonly property var info: row?.extra ?? null
    readonly property var progress: info ? Extras.progress[info.id] ?? null : null
    readonly property bool working: progress !== null && progress.state !== "failed"

    spacing: 10

    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: text !== ""
        width: Math.min(implicitWidth, 200)
        wrapMode: Text.Wrap
        text: !extra.info ? ""
            : extra.progress?.state === "failed" ? extra.progress.note
            : extra.working ? (extra.progress.percent > 0 ? `${extra.progress.note} ${extra.progress.percent}%` : extra.progress.note)
            : extra.info.installed ? qsTr("Installed")
            : !Extras.writable ? qsTr("An administrator can download this")
            : Extras.sizeOf(extra.info)
        color: extra.progress?.state === "failed" ? Theme.danger : Theme.textBody
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }
    DialogButton {
        visible: extra.info !== null && !extra.working && Extras.writable
        text: !extra.info ? "" : extra.info.installed ? qsTr("Remove") : extra.progress ? qsTr("Try again") : qsTr("Download")
        onActivated: extra.info.installed ? Extras.remove(extra.info.id) : Extras.install(extra.info.id)
    }
}
