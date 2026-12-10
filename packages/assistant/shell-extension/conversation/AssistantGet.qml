// What the assistant shows while its model isn't on this computer: what the
// model is, and the way to get it, through the one queue (Downloads.qml), with
// how far it is. Only those who may download extras can (Extras.qml).
import QtQuick
import qs.controls
import qs.extras
import qs.services
import qs.assistant

Column {
    id: get

    readonly property var extra: Assistant.extra
    readonly property var progress: Assistant.download

    spacing: 10

    Text {
        width: get.width
        text: !get.extra ? (Assistant.model ? qsTr("%1 can't be reached.").arg(Assistant.model.name) : qsTr("No model is set up for the assistant."))
            : qsTr("The assistant runs on this computer, so nothing you ask leaves it. It needs its model, %1, a download of %2.")
                .arg(get.extra.credits?.[0]?.work ?? Assistant.model?.name ?? "").arg(Extras.sizeOf(get.extra))
        color: Theme.ink
        wrapMode: Text.Wrap
        lineHeight: 1.4
        font { family: Theme.font; pixelSize: Theme.fontSize(13) }
    }
    Text {
        width: get.width
        visible: text !== ""
        text: !get.extra ? ""
            : get.progress?.state === "failed" ? get.progress.note
            : get.progress ? qsTr("%1 · Settings > Downloads shows it too").arg(get.progress.note + (get.progress.percent > 0 ? ` ${get.progress.percent}%` : "…"))
            : !Extras.writable ? qsTr("An administrator can download it, in Settings > Assistant.")
            : get.extra.fits === false ? qsTr("This computer has little memory for it, so it may be slow.") : ""
        color: get.progress?.state === "failed" ? Theme.danger : Theme.inkFaint
        wrapMode: Text.Wrap
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }
    Rectangle {
        visible: get.progress?.state === "working"
        width: get.width
        height: 3
        color: Theme.veil(0.08)

        Rectangle {
            // From the start: the right in a language written right to left.
            anchors.left: parent.left
            width: parent.width * (get.progress?.percent ?? 0) / 100
            height: parent.height
            color: Theme.accent
        }
    }
    DialogButton {
        visible: get.extra !== null && Extras.writable && (!get.progress || get.progress.state === "failed")
        text: get.progress?.state === "failed" ? qsTr("Try again") : qsTr("Download · %1").arg(get.extra ? Extras.sizeOf(get.extra) : "")
        strong: true
        onActivated: Assistant.getModel()
    }
}
