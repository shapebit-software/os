// One theme in Settings' Themes (ThemesPage.qml): a small window and a
// popover drawn in its colors, with the accent, and below, its title; a ring
// while it is the one chosen. Under the pointer the desktop shows it for a
// moment (Theme.previewTheme). One's own shows ×, on the pointer, which
// then asks Delete.
// A small picture of the theme's colors: not mirrored.
import QtQuick
import qs.controls
import qs.services

Column {
    id: tile

    // The theme, as Themes.named gives it.
    required property var theme
    property bool current
    property bool deletable
    property bool asking
    signal chosen
    signal deleted

    readonly property var window: theme.window
    readonly property var popover: theme.popover

    spacing: 6

    // Not shown once it is gone, such as when Settings closes under the pointer.
    Component.onDestruction: if (Theme.previewTheme === tile.theme)
        Theme.previewTheme = null

    Item {
        width: tile.width
        height: Math.round(width * 10 / 16)

        Rectangle {
            visible: tile.current
            anchors.fill: parent
            anchors.margins: -3
            color: "transparent"
            border.width: 2
            border.color: Theme.accent
        }
        Rectangle {
            id: ground

            anchors.fill: parent
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true
            color: tile.window.background
            border.color: Theme.line
            clip: true

            // A window: its surface, with text and a button in the accent.
            Rectangle {
                x: parent.width * 0.08
                y: parent.height * 0.14
                width: parent.width * 0.58
                height: parent.height * 0.72
                radius: 4
                color: tile.window.surface
                border.color: tile.window.line

                Column {
                    x: 8
                    y: 9
                    spacing: 5

                    Rectangle {
                        width: ground.width * 0.3
                        height: 4
                        radius: 2
                        color: tile.window.textStrong
                    }
                    Rectangle {
                        width: ground.width * 0.4
                        height: 3
                        radius: 1.5
                        color: tile.window.textBody
                    }
                    Rectangle {
                        width: ground.width * 0.34
                        height: 3
                        radius: 1.5
                        color: tile.window.textMuted
                    }
                    Rectangle {
                        width: ground.width * 0.4
                        height: 8
                        radius: 3
                        color: tile.window.fill
                    }
                }
                Rectangle {
                    anchors { left: parent.left; bottom: parent.bottom; margins: 8 }
                    width: ground.width * 0.14
                    height: 9
                    radius: 4.5
                    color: Theme.accent
                }
            }
            // A popover: its glass, with its text.
            Rectangle {
                x: parent.width * 0.56
                y: parent.height * 0.3
                width: parent.width * 0.36
                height: parent.height * 0.5
                radius: 6
                border.color: tile.popover.line
                gradient: Gradient {
                    GradientStop { position: 0; color: tile.popover.glassTop }
                    GradientStop { position: 1; color: tile.popover.glassBottom }
                }

                Column {
                    x: 7
                    y: 8
                    spacing: 4

                    Rectangle {
                        width: ground.width * 0.18
                        height: 3
                        radius: 1.5
                        color: tile.popover.textStrong
                    }
                    Rectangle {
                        width: ground.width * 0.22
                        height: 3
                        radius: 1.5
                        color: tile.popover.textBody
                    }
                    Rectangle {
                        width: ground.width * 0.14
                        height: 3
                        radius: 1.5
                        color: tile.popover.textMuted
                    }
                }
            }
        }

        Press {
            name: ThemeSettings.titleOf(tile.theme)
            onActivated: tile.chosen()
        }
        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: {
                if (hovered) {
                    Theme.previewTheme = tile.theme;
                } else {
                    tile.asking = false;
                    if (Theme.previewTheme === tile.theme)
                        Theme.previewTheme = null;
                }
            }
        }

        // One's own: ×, then Delete.
        Rectangle {
            visible: tile.deletable && (hover.hovered || tile.asking)
            anchors { right: parent.right; top: parent.top; margins: 6 }
            width: tile.asking ? deleteText.implicitWidth + 16 : 20
            height: 20
            radius: 10
            color: tile.asking ? Theme.dangerFill : Theme.surface
            opacity: 0.95

            Icon {
                anchors.centerIn: parent
                visible: !tile.asking
                height: 8
                gridWidth: 10
                gridHeight: 10
                strokeWidth: 1.5
                color: Theme.textBody
                strokes: "M2 2l6 6M8 2l-6 6"
            }
            Text {
                id: deleteText
                anchors.centerIn: parent
                visible: tile.asking
                text: qsTr("Delete")
                color: Theme.textOnAccent
                font { family: Theme.font; pixelSize: Theme.fontSize(11); weight: Font.Medium }
            }
            Press {
                name: tile.asking ? qsTr("Delete %1, sure?").arg(ThemeSettings.titleOf(tile.theme)) : qsTr("Delete %1").arg(ThemeSettings.titleOf(tile.theme))
                onActivated: {
                    if (tile.asking) {
                        tile.asking = false;
                        tile.deleted();
                    } else {
                        tile.asking = true;
                    }
                }
            }
        }
    }

    Text {
        width: tile.width
        text: ThemeSettings.titleOf(tile.theme)
        elide: Text.ElideRight
        color: tile.current ? Theme.textStrong : Theme.textMuted
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }
}
