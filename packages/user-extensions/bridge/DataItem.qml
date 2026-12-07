// An item of one of the person's own extensions on a bar (UserExtensions.qml):
// its icon, a theme's or its own picture, or else its label, with its badge
// and its tooltip. A click opens its panel, or tells the extension.
import QtQuick
import Quickshell
import qs.controls
import qs.services
import qs.userextensions

BarButton {
    id: button

    readonly property var entry: UserExtensions.items[itemId] ?? null
    readonly property string picture: !entry?.icon ? "" : entry.icon.startsWith("file://") ? entry.icon
        : Quickshell.iconPath(entry.icon, true)

    open: !!entry?.panel && isOpen(entry.panel)
    onClicked: {
        if (!entry)
            return;
        if (entry.panel)
            toggle(entry.panel);
        else
            UserExtensions.send(entry.extension, { tap: entry.item, screen: screenName });
    }

    Image {
        visible: button.picture !== ""
        width: 18
        height: 18
        sourceSize: Qt.size(36, 36)
        source: button.picture
        fillMode: Image.PreserveAspectFit
    }
    Text {
        visible: button.picture === ""
        text: button.entry?.label ?? ""
        color: button.wallpaperRoles.textBody
        font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
    }
    Rectangle {
        visible: (button.entry?.badge ?? "") !== ""
        // On the button's corner, as a badge is in every language: not mirrored.
        x: button.width - width - 3
        y: 3
        width: Math.max(14, badge.width + 6)
        height: 14
        radius: 7
        color: Theme.accent

        Text {
            id: badge
            anchors.centerIn: parent
            text: button.entry?.badge ?? ""
            color: Theme.textOnAccent
            font { family: Theme.font; pixelSize: Theme.fontSize(9); weight: Font.Bold }
        }
    }

    Tooltip {
        target: button
        edge: button.bar?.edge ?? "Top"
        hovered: button.hovered && !button.open && (button.entry?.tooltip ?? "") !== ""
        text: button.entry?.tooltip ?? ""
    }
}
