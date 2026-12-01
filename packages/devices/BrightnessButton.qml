// The display's brightness on a bar, which opens its panel
// (BrightnessPanel.qml).
import QtQuick
import qs.controls
import qs.services
import qs.devices

BarButton {
    open: isOpen("brightness")
    onClicked: toggle("brightness")

    Icon { strokes: Brightness.icon }
}
