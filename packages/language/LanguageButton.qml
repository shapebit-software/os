// The input language on a bar, which opens its panel (LanguagePanel.qml): a
// speech bubble with the active keyboard layout's language.
import QtQuick
import qs.controls
import qs.services
import qs.language

BarButton {
    id: button

    open: isOpen("language")
    onClicked: toggle("language")

    Icon {
        gridWidth: 20
        strokes: "M3 1.8h14a1.4 1.4 0 0 1 1.4 1.4v7.2a1.4 1.4 0 0 1-1.4 1.4H8.2"
            + "l-3.6 2.8v-2.8H3a1.4 1.4 0 0 1-1.4-1.4V3.2A1.4 1.4 0 0 1 3 1.8z"

        Text {
            y: 2
            width: parent.width
            height: 11
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: Keyboard.code
            color: button.wallpaperRoles.textStrong
            font { family: Theme.font; pixelSize: Theme.fontSize(8); weight: Font.ExtraBold }
        }
    }
}
