// The start of the top line: the date and the time, then what the screen
// adds, such as how many notifications wait.
import QtQuick

Row {
    id: line

    property date now
    // As Qt.formatTime writes it: the person's, on the lock screen.
    property string timeFormat: "HH:mm"

    height: 44 * Style.unit
    spacing: 8 * Style.unit

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.locale().toString(line.now, "ddd d MMM")
        color: Style.muted
        font.family: Style.font
        font.pixelSize: 13 * Style.unit
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatTime(line.now, line.timeFormat)
        color: Style.text
        font.family: Style.font
        font.pixelSize: 13 * Style.unit
        font.weight: Font.DemiBold
    }
}
