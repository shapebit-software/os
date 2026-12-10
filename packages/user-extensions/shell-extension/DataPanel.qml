// The panel of one of the person's own extensions (UserExtensions.qml),
// whichever is open on this screen: one serves them all, and takes the open
// one's name. It always says whose it is, so that none passes for the
// system's, and draws its rows as Settings' (SettingsRow.qml).
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.settings
import qs.userextensions

BarPanel {
    id: panel

    readonly property var shown: UserExtensions.panelOf(Shell.panel)
    readonly property var rows: shown ? UserExtensions.rowsOf(shown.extension, shown.rows) : []

    name: shown ? Shell.panel : "user-extensions"
    panelWidth: 320

    Text {
        width: panel.panelWidth - 2 * panel.padding
        text: panel.shown?.name ?? ""
        elide: Text.ElideRight
        color: Theme.textStrong
        font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.DemiBold }
    }
    Repeater {
        model: panel.rows.length

        SettingsRow {
            required property int index

            width: panel.panelWidth - 2 * panel.padding
            height: implicitHeight
            modelData: panel.rows[index] ?? {}
        }
    }
}
