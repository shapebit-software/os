// The battery on a bar, which opens its panel (BatteryPanel.qml), with the
// power profile: the outline and its tip, the charge as a bar inside, and
// over it the percentage, after a bolt while charging; red when low.
import QtQuick
import qs.controls
import qs.services
import qs.devices

BarButton {
    id: button

    open: isOpen("battery")
    onClicked: toggle("battery")

    // The outline and its tip, the charge as a bar inside, and over
    // it the percentage, after a bolt while charging; red when low.
    Item {
        id: icon

        readonly property color color: Battery.low ? Theme.danger : button.wallpaperRoles.textBody
        readonly property bool percentage: DevicesSettings.batteryPercentage === "Shown"

        width: 28
        height: 13

        Rectangle {
            id: body

            width: 25
            height: parent.height
            radius: 3.5
            color: "transparent"
            border.width: 1.2
            border.color: icon.color

            Rectangle {
                // A battery's picture, the same in every language: not mirrored.
                x: 2
                y: 2
                width: (parent.width - 4) * Math.max(0.08, Battery.percent / 100)
                height: parent.height - 4
                radius: 1.5
                color: icon.color
                opacity: icon.percentage ? 0.3 : 1
            }
            Row {
                anchors.centerIn: parent
                spacing: 1

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Battery.charging
                    height: 8
                    gridWidth: 6
                    gridHeight: 10
                    color: icon.color
                    fills: Battery.bolt
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: icon.percentage
                    text: Battery.percent
                    color: icon.color
                    font { family: Theme.font; pixelSize: Theme.fontSize(9); weight: Font.Bold }
                }
            }
        }
        Rectangle {
            // Its tip: not mirrored.
            x: body.width + 1
            anchors.verticalCenter: parent.verticalCenter
            width: 2
            height: 5
            radius: 1
            color: icon.color
        }
    }

    Tooltip {
        target: button
        edge: button.bar?.edge ?? "Top"
        hovered: button.hovered && !button.open
        text: [Battery.percent + "%", Battery.timeText].filter(t => t).join(" · ")
    }
}
