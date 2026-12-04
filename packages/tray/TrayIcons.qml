// The background apps' icons on a bar (BarItem.qml; Tray.qml): side by
// side, or stacked, each one on a card over the one before it, until the
// pointer is on them, when they spread out side by side. A click on an icon does what its
// application does for one, such as showing its window; a middle click, its
// second action; a right click opens its menu (TrayMenu.qml), as does a
// click where the menu is all the application has; the wheel is passed on.
// An icon that asks for attention has a dot. An icon the theme lacks shows
// as a plain application's, and a symbolic one takes the bar's text color.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.controls
import qs.services
import qs.tray
import "tray.js" as Logic

BarItem {
    id: tray

    // Each icon's place along the bar, and the space between two places.
    readonly property int place: 24
    readonly property int spacing: 2
    readonly property bool menuOpen: Shell.isOpen("tray", screenName)
    // Spread out: always side by side; stacked, under the pointer and while
    // a menu is open.
    readonly property bool open: !Tray.stacked || hover.hovered || menuOpen
    // How far apart the icons stand, which moves as they spread and stack.
    property real pitch: Logic.pitch(place, spacing, Tray.stacked, open)
    readonly property real length: Logic.length(Tray.items.length, place, pitch) + (tile ? 12 : 0)

    function showMenu(entry: SystemTrayItem, from: Item) {
        if (!entry.hasMenu)
            return;
        // Another icon's menu closes first; the same one's closes instead.
        if (menuOpen && Tray.menuOf !== entry)
            Shell.close();
        Tray.menuOf = entry;
        bar.open("tray", from);
    }

    implicitWidth: bar.vertical ? size : length
    implicitHeight: bar.vertical ? length : size

    Behavior on pitch {
        NumberAnimation { duration: Theme.duration(140); easing.type: Easing.OutCubic }
    }

    Glass {
        anchors.fill: parent
        visible: tray.tile
    }

    HoverHandler {
        id: hover
    }

    Repeater {
        // Keeps the icons that stay as others come and go.
        model: ScriptModel {
            values: Tray.items
        }

        Item {
            id: icon

            required property SystemTrayItem modelData
            required property int index
            readonly property real along: (tray.tile ? 6 : 0) + index * tray.pitch
            readonly property real across: (tray.size - tray.place) / 2
            readonly property string name: Logic.iconName(modelData.icon)
            readonly property bool current: tray.menuOpen && Tray.menuOf === modelData

            // Along the bar, from its start (ShellBar.qml).
            x: tray.bar.vertical ? across : Mirror.x(icon, along)
            y: tray.bar.vertical ? along : across
            width: tray.place
            height: tray.place

            function activate() {
                if (modelData.onlyMenu)
                    tray.showMenu(modelData, icon);
                else
                    modelData.activate();
            }

            // The keyboard reaches it on the bars (Super+B): Space or Enter
            // is its click, the Menu key or Shift+F10 its menu.
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: modelData.tooltipTitle || modelData.title
            Accessible.onPressAction: activate()
            Keys.onSpacePressed: activate()
            Keys.onReturnPressed: activate()
            Keys.onMenuPressed: tray.showMenu(modelData, icon)
            Keys.onPressed: event => {
                if (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier) {
                    tray.showMenu(modelData, icon);
                    event.accepted = true;
                }
            }

            FocusRing {}

            // Stacked, a white card with round corners behind the icon,
            // which covers the one before it.
            Rectangle {
                id: card
                anchors.fill: parent
                visible: Tray.stacked
                radius: 6
                color: Theme.surface
                border.color: Theme.popoverRing
            }
            Rectangle {
                anchors.fill: parent
                visible: tray.open
                radius: card.radius
                color: Tray.stacked ? Theme.veil(icon.current ? 0.16 : 0.1)
                    : icon.current ? tray.wallpaperRoles.fill : tray.wallpaperRoles.shade
                opacity: icon.current ? 1 : iconHover.hovered ? (Tray.stacked ? 1 : 0.14) : 0
            }
            IconImage {
                anchors.centerIn: parent
                implicitSize: Tray.stacked ? 16 : 18
                source: icon.name ? Quickshell.iconPath(icon.name, "application-x-executable") : icon.modelData.icon
                layer.enabled: Logic.symbolic(icon.modelData.icon)
                layer.effect: MultiEffect {
                    brightness: Tray.stacked ? 0 : tray.wallpaperRoles === Theme.overLight ? -1 : 1
                    colorization: 1
                    colorizationColor: Tray.stacked ? Theme.ink : tray.wallpaperRoles.textBody
                }
            }
            Rectangle {
                // On the icon: not mirrored.
                x: parent.width - 8
                y: 2
                visible: Tray.needsAttention(icon.modelData)
                width: 6
                height: 6
                radius: 3
                color: Theme.accent
            }

            TapHandler {
                onTapped: icon.activate()
            }
            TapHandler {
                acceptedButtons: Qt.MiddleButton
                onTapped: icon.modelData.secondaryActivate()
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: tray.showMenu(icon.modelData, icon)
            }
            WheelHandler {
                orientation: Qt.Horizontal | Qt.Vertical
                onWheel: event => {
                    const horizontal = event.angleDelta.y === 0;
                    icon.modelData.scroll(horizontal ? event.angleDelta.x : event.angleDelta.y, horizontal);
                }
            }
            HoverHandler {
                id: iconHover
                cursorShape: Qt.PointingHandCursor
            }

            Tooltip {
                target: icon
                edge: tray.bar.edge
                hovered: iconHover.hovered && tray.open && !tray.menuOpen
                text: icon.modelData.tooltipTitle || icon.modelData.title
            }
        }
    }
}
