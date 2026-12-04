// The bell on a bar, which opens the notifications' panel; a right click
// turns Do Not Disturb on and off. Struck through with Do Not Disturb, with
// a dot while there are new ones, and a badge with an arrow down while
// anything downloads or installs, which its panel shows.
import QtQuick
import qs.controls
import qs.downloads
import qs.notifications
import qs.services

BarButton {
    id: button

    open: isOpen("notifications")
    onClicked: toggle("notifications")
    onRightClicked: Notifications.setQuiet(NotificationsSettings.doNotDisturb ? "" : "Until turned off")

    Icon {
        strokes: "M4 10V6.2a4 4 0 0 1 8 0V10l1.2 1.4H2.8zM6.6 12.4a1.5 1.5 0 0 0 2.8 0"

        Icon {
            anchors.fill: parent
            visible: NotificationsSettings.doNotDisturb
            strokeWidth: 1.6
            strokes: "M2.5 2.5l11 11"
        }
        Rectangle {
            // On the icon, which is the same in every language: not mirrored.
            x: parent.width - 6
            y: 1
            visible: Notifications.unseen && !NotificationsSettings.doNotDisturb
            width: 6
            height: 6
            radius: 3
            color: Theme.accent
        }
        Rectangle {
            // On the icon: not mirrored.
            x: parent.width - 7
            y: parent.height - 8
            visible: Downloads.busy
            width: 10
            height: 10
            radius: 5
            color: Theme.accent

            Icon {
                anchors.centerIn: parent
                height: 8
                color: Theme.textOnAccent
                strokeWidth: 2
                strokes: "M8 3v9M4.4 8.6L8 12.2l3.6-3.6"
            }
        }
    }
}
