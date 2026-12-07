// The system menu on a bar, which opens it (AccountPanel.qml): the way to
// Settings, so it cannot be hidden.
import QtQuick
import qs.controls

BarButton {
    open: isOpen("account")
    onClicked: toggle("account")

    Icon {
        strokes: "M1.7 8a6.3 6.3 0 1 0 12.6 0a6.3 6.3 0 1 0-12.6 0z"
            + "M5.9 6.6a2.1 2.1 0 1 0 4.2 0a2.1 2.1 0 1 0-4.2 0z"
            + "M4.1 12.8c.8-1.6 2.2-2.4 3.9-2.4s3.1.8 3.9 2.4"
    }
}
