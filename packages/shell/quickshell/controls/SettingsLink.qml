// Words in the accent that do something when clicked, or with the keyboard
// (Press), in Settings: such as Remove, Add, or Edit beside a row. `name`
// says what it does for a screen reader, when its words alone do not.
import QtQuick
import qs.services

Text {
    id: link

    property string name: text
    signal tapped

    color: Theme.accentText
    font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }

    Press {
        name: link.name
        onActivated: link.tapped()
    }
    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
}
