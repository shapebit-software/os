// The clock on a bar (Extension.qml's items): across it, the day, lighter,
// then the time (Time.qml); along a side, the time in two lines. On a bar
// that floats, on glass.
import QtQuick
import Quickshell
import qs.controls
import qs.services
import qs.clock

BarItem {
    id: clock

    implicitWidth: vertical ? size : text.width + (tile ? 24 : 6)
    implicitHeight: vertical ? text.height + 12 : size

    SystemClock {
        id: time
        precision: Time.seconds ? SystemClock.Seconds : SystemClock.Minutes
    }
    Glass {
        anchors.fill: parent
        visible: clock.tile
    }
    Row {
        id: text

        anchors.centerIn: parent
        spacing: 8

        Text {
            id: day
            visible: !clock.vertical && text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: Time.barDatePattern ? Time.formatDate(time.date, Time.barDatePattern) : ""
            color: clock.wallpaperRoles.textBody
            opacity: 0.72
            font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
        }
        // On the day's baseline, so both sit on one line; as wide as its
        // widest digits, so what follows the clock holds still as the time
        // changes.
        Text {
            id: now
            width: clock.vertical ? implicitWidth : Math.ceil(widest.width)
            y: day.visible ? day.y + day.baselineOffset - baselineOffset : (parent.height - height) / 2
            horizontalAlignment: clock.vertical ? Text.AlignHCenter : Text.AlignLeft
            text: clock.vertical
                ? Qt.formatTime(time.date, Time.barTimePattern).replace(/[: ]/, "\n")
                : Qt.formatTime(time.date, Time.barTimePattern)
            color: clock.wallpaperRoles.textBody
            lineHeight: 0.95
            font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.DemiBold }

            TextMetrics {
                id: widest
                font: now.font
                text: now.text.replace(/\d/g, "0")
            }
        }
    }
}
