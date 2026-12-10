// A setting's value, at the right of its row, with a chevron when it opens
// a page (SettingsRow.qml).
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services

Row {
    id: value

    // The row's { label, detail, value, open() }.
    required property var setting
    readonly property bool opens: setting.open !== undefined

    spacing: 10
    activeFocusOnTab: opens
    Accessible.role: opens ? Accessible.Button : Accessible.StaticText
    Accessible.name: `${setting.label ?? ""}: ${setting.value ?? ""}`
    Accessible.description: setting.detail ?? ""
    Accessible.onPressAction: if (opens) setting.open()
    Keys.onSpacePressed: if (opens) setting.open()
    Keys.onReturnPressed: if (opens) setting.open()

    FocusRing {}

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: value.setting.value ?? ""
        color: Theme.textBody
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }
    Icon {
        visible: value.opens
        anchors.verticalCenter: parent.verticalCenter
        height: 10
        gridWidth: 10
        gridHeight: 10
        strokeWidth: 1.3
        color: Theme.textBody
        strokes: "M3.5 2l3 3-3 3"
    }

    TapHandler {
        enabled: value.opens
        onTapped: value.setting.open()
    }
    HoverHandler {
        enabled: value.opens
        cursorShape: Qt.PointingHandCursor
    }
}
