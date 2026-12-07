// The display's brightness on a bar, which opens its panel
// (BrightnessPanel.qml); the wheel changes the built-in display's, or else
// the first external one's.
import QtQuick
import qs.controls
import qs.services
import qs.devices

BarButton {
    open: isOpen("brightness")
    onClicked: toggle("brightness")
    onScrolled: steps => Brightness.step(steps * 0.05)

    Icon { strokes: Brightness.icon }
}
