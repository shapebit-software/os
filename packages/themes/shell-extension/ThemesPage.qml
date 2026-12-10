// Settings' Themes page (extension.qml): the light themes and the dark ones,
// ShapeBit's, the system's, and one's own (ThemeSettings.qml), each a tile
// (ThemeTile.qml), which a click chooses for its appearance and the pointer
// shows for a moment. + adds one's own, a .toml file picked in the portal's
// file chooser (`choose-file`); one's own can be deleted.
pragma ComponentBehavior: Bound
import QtQuick
import ShapeBit.Themes
import qs.controls
import qs.services
import qs.themes

Column {
    id: page

    // What went wrong adding or removing one's own, or "".
    property string message
    readonly property int columns: 3
    readonly property real tileWidth: (width - (columns - 1) * 14) / columns
    // The file chooser, if the portal provides it.
    readonly property var chooseFile: Extensions.provided("choose-file")

    function addOwn() {
        page.message = "";
        page.chooseFile({
            title: qsTr("Add a theme"),
            accept: qsTr("Add"),
            filters: [{ name: qsTr("Themes"), patterns: ["*.toml"] }],
        }, paths => {
            if (paths.length)
                ThemeSettings.add(paths[0]);
        });
    }

    spacing: 12

    Component.onCompleted: ThemeSettings.refresh()
    Component.onDestruction: Theme.previewTheme = null

    Connections {
        target: ThemeSettings

        function onRefused(why: string) {
            page.message = why;
        }
    }

    component Heading: Text {
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
    }

    // The themes of one kind, each chosen with a click.
    component Group: Grid {
        id: group

        required property var themes
        required property string kind

        columns: page.columns
        columnSpacing: 14
        rowSpacing: 14

        Repeater {
            model: group.themes

            ThemeTile {
                required property var modelData
                width: page.tileWidth
                theme: Themes.named(modelData.id, "shapebit-" + group.kind)
                current: (group.kind === "dark" ? Theme.darkTheme : Theme.lightTheme).id === modelData.id
                deletable: modelData.origin === "mine"
                onChosen: ThemeSettings.choose(modelData.id, group.kind)
                onDeleted: ThemeSettings.remove(modelData.id)
            }
        }
    }

    Text {
        visible: text !== ""
        width: page.width
        text: ThemeSettings.busy ? qsTr("Adding…") : page.message
        wrapMode: Text.Wrap
        color: ThemeSettings.busy ? Theme.textMuted : Theme.dangerInk
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }

    Heading {
        text: qsTr("Light")
    }
    Group {
        themes: ThemeSettings.lightThemes
        kind: "light"
    }

    Heading {
        topPadding: 6
        text: qsTr("Dark")
    }
    Group {
        themes: ThemeSettings.darkThemes
        kind: "dark"
    }

    // +: one's own, picked in the file chooser; it goes with its kind.
    Heading {
        visible: !!page.chooseFile
        topPadding: 6
        text: qsTr("Your own")
    }
    Rectangle {
        visible: !!page.chooseFile
        width: page.tileWidth
        height: Math.round(width * 10 / 16)
        color: addHover.hovered ? Theme.hover : "transparent"
        border.color: Theme.line

        Icon {
            anchors.centerIn: parent
            height: 14
            gridWidth: 12
            gridHeight: 12
            strokeWidth: 1.4
            color: Theme.textMuted
            strokes: "M6 1.5v9M1.5 6h9"
        }
        Press {
            name: qsTr("Add a theme")
            enabled: !ThemeSettings.busy
            onActivated: page.addOwn()
        }
        HoverHandler {
            id: addHover
            cursorShape: Qt.PointingHandCursor
        }
    }
    Text {
        visible: !!page.chooseFile
        width: page.width
        text: qsTr("A theme is a .toml file of colors; one of a theme's kind, light or dark, goes with the others of its kind.")
        wrapMode: Text.Wrap
        color: Theme.textFaint
        font { family: Theme.font; pixelSize: Theme.fontSize(11) }
    }
}
