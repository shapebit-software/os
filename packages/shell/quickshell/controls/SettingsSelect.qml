// A drop-down list in Settings, for choices too long to show side by side.
// Qt's ComboBox takes the keyboard: Space opens it, the arrows choose.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import qs.controls
import qs.services

ComboBox {
    id: select

    // Each option is [label, value].
    property var options: []
    property var selected
    // What it chooses, for a screen reader, such as its row's label.
    property string name
    signal picked(var value)

    Accessible.name: name

    model: options.map(o => o[0])
    currentIndex: options.findIndex(o => o[1] === selected)
    onActivated: index => picked(options[index][1])
    implicitWidth: Math.max(120, contentItem.implicitWidth + 40)
    implicitHeight: 30
    font { family: Theme.font; pixelSize: Theme.fontSize(12) }

    background: Rectangle {
        color: Theme.surface
        border.color: select.hovered ? Theme.lineHover : Theme.lineStrong

        FocusRing {
            visible: select.visualFocus
        }
    }
    contentItem: Text {
        leftPadding: 10
        rightPadding: 10
        // At the start, the right where the windows mirror (ComboBox's mirrored).
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignVCenter
        text: select.displayText
        color: Theme.textStrong
        font: select.font
    }
    indicator: Icon {
        x: select.mirrored ? 10 : select.width - width - 10
        y: (select.height - height) / 2
        height: 10
        gridWidth: 10
        gridHeight: 10
        strokeWidth: 1.3
        color: Theme.textBody
        strokes: "M2 3.5l3 3 3-3"
    }
}
