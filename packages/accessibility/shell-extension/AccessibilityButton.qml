// Accessibility's quick switches on a bar, which open their panel
// (AccessibilityPanel.qml): a person standing with open arms.
import QtQuick
import qs.controls
import qs.services
import qs.accessibility

BarButton {
    open: isOpen("accessibility")
    onClicked: toggle("accessibility")

    Icon {
        strokes: "M8 1.8a.9.9 0 1 0 0 1.8a.9.9 0 1 0 0-1.8zM3 5.2l5 1.1 5-1.1M8 6.3v3.2l-2.4 4.2M8 9.5l2.4 4.2"
    }
}
