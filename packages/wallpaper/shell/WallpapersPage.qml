// Settings' Wallpapers page (extension.qml): the adaptive wallpapers, then
// the pictures, the system's and one's own (WallpaperSettings.qml), each a
// tile (WallpaperTile.qml). A picture is chosen with a click; an adaptive
// wallpaper opens, to choose it changing, or to keep one of its states, of
// a season and a time of day, now's at first. + adds one's own, a picture,
// or an adaptive wallpaper by its .zip or its wallpaper.json, picked in the
// portal's file chooser (`choose-file`); one's own can be deleted.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.wallpaper
import Wallpaper as Backgrounds

Column {
    id: page

    // The adaptive wallpaper open, or "" for all of them.
    property string opened
    // What went wrong adding one's own, or "".
    property string message
    readonly property int columns: 3
    readonly property real tileWidth: (width - (columns - 1) * 14) / columns
    // The file chooser, if the portal provides it.
    readonly property var chooseFile: Extensions.provided("choose-file")

    signal navigated

    function open(name: string) {
        opened = name;
        message = "";
        const now = Backgrounds.Presets.now(WallpaperSettings.place);
        adaptiveView.season = now.season;
        adaptiveView.time = now.time;
        navigated();
    }

    function addOwn() {
        page.message = "";
        page.chooseFile({
            title: qsTr("Add a wallpaper"),
            accept: qsTr("Add"),
            filters: [{ name: qsTr("Pictures and wallpapers"), patterns: ["*.png", "*.jpg", "*.jpeg", "*.zip", "wallpaper.json"] }],
        }, paths => {
            if (paths.length) {
                WallpaperSettings.chooseAdded = true;
                WallpaperSettings.add(paths[0]);
            }
        });
    }

    spacing: 12

    Connections {
        target: WallpaperSettings

        function onRefused(why: string) {
            page.message = why;
        }
        function onRemoved(name: string) {
            if (page.opened === name)
                page.open("");
        }
    }

    component Heading: Text {
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
    }

    Text {
        visible: text !== ""
        width: page.width
        text: WallpaperSettings.busy ? qsTr("Adding…") : page.message
        wrapMode: Text.Wrap
        color: WallpaperSettings.busy ? Theme.textMuted : Theme.dangerInk
        font { family: Theme.font; pixelSize: 12 }
    }

    // All of them.
    Column {
        visible: page.opened === ""
        width: page.width
        spacing: 12

        Heading {
            text: qsTr("Adaptive")
        }
        Grid {
            columns: page.columns
            columnSpacing: 14
            rowSpacing: 14

            Repeater {
                model: WallpaperSettings.adaptiveNames

                WallpaperTile {
                    required property string modelData
                    width: page.tileWidth
                    preview: WallpaperSettings.previewOf(WallpaperSettings.fileOf(modelData))
                    title: WallpaperSettings.titleOf(modelData)
                    adaptive: true
                    current: WallpaperSettings.adaptiveOf(WallpaperSettings.wallpaper) === modelData
                    deletable: modelData.startsWith("mine/")
                    onChosen: page.open(modelData)
                    onDeleted: WallpaperSettings.remove(modelData)
                }
            }
        }

        Heading {
            topPadding: 6
            text: qsTr("Pictures")
        }
        Grid {
            columns: page.columns
            columnSpacing: 14
            rowSpacing: 14

            Repeater {
                model: WallpaperSettings.pictureNames

                WallpaperTile {
                    required property string modelData
                    width: page.tileWidth
                    preview: WallpaperSettings.previewOf(WallpaperSettings.fileOf(modelData))
                    title: WallpaperSettings.titleOf(modelData)
                    current: WallpaperSettings.wallpaper === modelData
                    deletable: modelData.startsWith("mine/")
                    onChosen: WallpaperSettings.wallpaper = modelData
                    onDeleted: WallpaperSettings.remove(modelData)
                }
            }

            // +: one's own, picked in the file chooser.
            Rectangle {
                visible: !!page.chooseFile
                width: page.tileWidth
                height: Math.round(width * 9 / 16)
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
                TapHandler {
                    enabled: !WallpaperSettings.busy
                    onTapped: page.addOwn()
                }
                HoverHandler {
                    id: addHover
                    cursorShape: Qt.PointingHandCursor
                }
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Add a wallpaper")
            }
        }
    }

    // One adaptive wallpaper: it changing, or one of its states kept.
    Column {
        id: adaptiveView

        // Which states show: of a season and a time of day.
        property string season
        property string time
        readonly property var shown: WallpaperSettings.statesOf(page.opened).filter(state => {
            const when = state.when ?? {};
            return (!when.season || when.season === adaptiveView.season) && (!when.time || when.time === adaptiveView.time);
        })
        // Whether its states differ by these at all.
        readonly property bool seasons: WallpaperSettings.statesOf(page.opened).some(state => state.when?.season)
        readonly property bool times: WallpaperSettings.statesOf(page.opened).some(state => state.when?.time)

        visible: page.opened !== ""
        width: page.width
        spacing: 12

        Row {
            spacing: 8

            Text {
                text: "‹"
                color: Theme.accentText
                font { family: Theme.font; pixelSize: 15; weight: Font.Medium }

                TapHandler {
                    onTapped: page.open("")
                }
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("All wallpapers")
            }
            Text {
                text: WallpaperSettings.titleOf(page.opened)
                color: Theme.textStrong
                font { family: Theme.font; pixelSize: 14; weight: Font.Medium }
            }
        }

        Grid {
            columns: page.columns
            columnSpacing: 14
            rowSpacing: 14

            WallpaperTile {
                width: page.tileWidth
                preview: WallpaperSettings.previewOf(WallpaperSettings.fileOf(page.opened))
                title: qsTr("Changing")
                adaptive: true
                current: WallpaperSettings.wallpaper === page.opened
                onChosen: WallpaperSettings.wallpaper = page.opened
            }
        }

        Row {
            topPadding: 6
            spacing: 10

            SettingsChoice {
                visible: adaptiveView.seasons
                options: [["Spring", "spring"], ["Summer", "summer"], ["Autumn", "autumn"], ["Winter", "winter"]]
                selected: adaptiveView.season
                onPicked: value => adaptiveView.season = value
            }
            SettingsChoice {
                visible: adaptiveView.times
                options: [["Day", "day"], ["Night", "night"]]
                selected: adaptiveView.time
                onPicked: value => adaptiveView.time = value
            }
        }
        Grid {
            columns: page.columns
            columnSpacing: 14
            rowSpacing: 14

            Repeater {
                model: adaptiveView.shown

                WallpaperTile {
                    required property var modelData
                    width: page.tileWidth
                    preview: modelData.preview
                    // Its name's words but the season and time shown.
                    title: WallpaperSettings.titleOf(modelData.id.split("-")
                        .filter(word => word !== adaptiveView.season && word !== adaptiveView.time).join("-") || modelData.id)
                    current: WallpaperSettings.wallpaper === page.opened + "/" + modelData.id
                    onChosen: WallpaperSettings.wallpaper = page.opened + "/" + modelData.id
                }
            }
        }

        Text {
            topPadding: 6
            width: page.width
            visible: text !== ""
            text: WallpaperSettings.creditOf(page.opened)
            wrapMode: Text.Wrap
            color: Theme.textFaint
            font { family: Theme.font; pixelSize: 11 }
        }
    }
}
