// Settings' Wallpapers page (extension.qml): the adaptive wallpapers, then
// the pictures, the system's and one's own (WallpaperSettings.qml), each a
// tile (WallpaperTile.qml). A picture is chosen with a click; an adaptive
// wallpaper opens, to choose it changing, or to keep one of its states,
// found by the season, the time of day, and here. Add… adds one's own, a
// picture or an adaptive wallpaper, a folder or .zip with a wallpaper.json;
// one's own can be deleted.
pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.controls
import qs.services
import qs.wallpaper

Column {
    id: page

    // What it shows: "all", one adaptive wallpaper ("adaptive", `opened`),
    // or the way to add one's own ("add").
    property string view: "all"
    property string opened
    // What adding one's own said went wrong, or "".
    property string message
    readonly property int columns: 3
    readonly property real tileWidth: (width - (columns - 1) * 14) / columns

    signal navigated

    function show(next: string, name: string) {
        view = next;
        opened = name ?? "";
        message = "";
        navigated();
    }

    spacing: 14

    Connections {
        target: WallpaperSettings

        function onAdded() {
            page.show("all", "");
        }
        function onRefused(why: string) {
            page.message = why;
        }
        function onRemoved(name: string) {
            if (page.opened === name)
                page.show("all", "");
        }
    }

    component Heading: Text {
        color: Theme.textStrong
        font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
    }
    component Note: Text {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 12 }
    }
    component Back: Text {
        text: "‹ " + qsTr("Wallpapers")
        color: Theme.accent
        font { family: Theme.font; pixelSize: 12; weight: Font.Medium }

        TapHandler {
            onTapped: page.show("all", "")
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
    }

    // What adding went wrong with, or that it is busy.
    Note {
        visible: text !== ""
        text: WallpaperSettings.busy ? qsTr("Adding…") : page.message
        color: WallpaperSettings.busy ? Theme.textMuted : Theme.dangerInk
    }

    // All of them.
    Column {
        visible: page.view === "all"
        width: page.width
        spacing: 14

        Heading {
            text: qsTr("Adaptive")
        }
        Note {
            text: qsTr("Each changes with the season, the time of day, and where you are. Open one to keep one of its pictures instead.")
        }
        Grid {
            columns: page.columns
            columnSpacing: 14
            rowSpacing: 16

            Repeater {
                model: WallpaperSettings.adaptiveNames

                WallpaperTile {
                    required property string modelData
                    width: page.tileWidth
                    preview: WallpaperSettings.previewOf(WallpaperSettings.fileOf(modelData))
                    title: WallpaperSettings.titleOf(modelData)
                    mark: modelData.startsWith("mine/") ? qsTr("Adaptive · yours") : qsTr("Adaptive")
                    current: WallpaperSettings.adaptiveOf(WallpaperSettings.wallpaper) === modelData
                    deletable: modelData.startsWith("mine/")
                    onChosen: page.show("adaptive", modelData)
                    onDeleted: WallpaperSettings.remove(modelData)
                }
            }
        }

        Heading {
            topPadding: 8
            text: qsTr("Pictures")
        }
        Grid {
            columns: page.columns
            columnSpacing: 14
            rowSpacing: 16

            Repeater {
                model: WallpaperSettings.pictureNames

                WallpaperTile {
                    required property string modelData
                    width: page.tileWidth
                    preview: WallpaperSettings.previewOf(WallpaperSettings.fileOf(modelData))
                    title: WallpaperSettings.titleOf(modelData)
                    mark: modelData.startsWith("mine/") ? qsTr("Yours") : ""
                    current: WallpaperSettings.wallpaper === modelData
                    deletable: modelData.startsWith("mine/")
                    onChosen: WallpaperSettings.wallpaper = modelData
                    onDeleted: WallpaperSettings.remove(modelData)
                }
            }

            // Add…: one's own.
            Column {
                width: page.tileWidth
                spacing: 6

                Rectangle {
                    width: parent.width
                    height: Math.round(width * 9 / 16)
                    color: addHover.hovered ? Theme.hover : Theme.surface
                    border.color: Theme.lineStrong

                    Column {
                        anchors.centerIn: parent
                        spacing: 6

                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 14
                            gridWidth: 12
                            gridHeight: 12
                            strokeWidth: 1.4
                            color: Theme.textMuted
                            strokes: "M6 1.5v9M1.5 6h9"
                        }
                        Text {
                            text: qsTr("Add…")
                            color: Theme.textBody
                            font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
                        }
                    }
                    TapHandler {
                        onTapped: page.show("add", "")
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
    }

    // One adaptive wallpaper: it changing, or one of its states kept.
    Column {
        id: adaptiveView

        // Which states show: by season, by the time of day, and here.
        property string season: "All"
        property string time: "All"
        property string where: "Everywhere"
        readonly property var shown: WallpaperSettings.statesOf(page.opened).filter(state => {
            const when = state.when ?? {};
            const place = WallpaperSettings.place;
            return (adaptiveView.season === "All" || !when.season || when.season === adaptiveView.season.toLowerCase())
                && (adaptiveView.time === "All" || !when.time || when.time === adaptiveView.time.toLowerCase())
                && (adaptiveView.where === "Everywhere" || !when.continent && !when.area
                    || when.area && when.area === place?.area
                    || !when.area && when.continent === place?.continent);
        })

        visible: page.view === "adaptive"
        width: page.width
        spacing: 14

        Back {}
        Heading {
            text: WallpaperSettings.titleOf(page.opened)
            font.pixelSize: 15
        }
        Note {
            visible: text !== ""
            text: WallpaperSettings.creditOf(page.opened)
            color: Theme.textFaint
            font.pixelSize: 11
        }

        WallpaperTile {
            width: page.tileWidth
            preview: WallpaperSettings.previewOf(WallpaperSettings.fileOf(page.opened))
            title: qsTr("Changes with the season and the time")
            mark: qsTr("Adaptive")
            current: WallpaperSettings.wallpaper === page.opened
            onChosen: WallpaperSettings.wallpaper = page.opened
        }

        Heading {
            topPadding: 8
            text: qsTr("Or keep one of its pictures")
        }
        Flow {
            width: page.width
            spacing: 10

            SettingsChoice {
                options: [["All seasons", "All"], "Spring", "Summer", "Autumn", "Winter"]
                selected: adaptiveView.season
                onPicked: value => adaptiveView.season = value
            }
            SettingsChoice {
                options: [["Day and night", "All"], "Day", "Night"]
                selected: adaptiveView.time
                onPicked: value => adaptiveView.time = value
            }
            SettingsChoice {
                visible: WallpaperSettings.place !== null
                options: ["Everywhere", "Here"]
                selected: adaptiveView.where
                onPicked: value => adaptiveView.where = value
            }
        }
        Grid {
            columns: page.columns
            columnSpacing: 14
            rowSpacing: 16

            Repeater {
                model: adaptiveView.shown

                WallpaperTile {
                    required property var modelData
                    width: page.tileWidth
                    preview: modelData.preview
                    title: WallpaperSettings.titleOf(modelData.id)
                    current: WallpaperSettings.wallpaper === page.opened + "/" + modelData.id
                    onChosen: WallpaperSettings.wallpaper = page.opened + "/" + modelData.id
                }
            }
        }
        Note {
            visible: adaptiveView.shown.length === 0
            text: qsTr("None of its pictures fit these.")
        }
    }

    // Adding one's own: a picture, or an adaptive wallpaper, a folder or a
    // .zip with a wallpaper.json, found from Pictures, Downloads, or home.
    Column {
        id: addView

        readonly property string home: Quickshell.env("HOME")

        visible: page.view === "add"
        width: page.width
        spacing: 14

        Back {}
        Heading {
            text: qsTr("Add a wallpaper")
            font.pixelSize: 15
        }
        Note {
            text: qsTr("A picture, PNG or JPEG, up to 50 MB; or an adaptive wallpaper: a folder or .zip with a wallpaper.json, up to 500 MB.")
        }
        Row {
            spacing: 14

            Repeater {
                model: [[qsTr("Pictures"), "/Pictures"], [qsTr("Downloads"), "/Downloads"], [qsTr("Home"), ""]]

                Text {
                    required property var modelData
                    readonly property string path: addView.home + modelData[1]
                    text: modelData[0]
                    color: files.folder.toString() === "file://" + path ? Theme.textStrong : Theme.accent
                    font { family: Theme.font; pixelSize: 12; weight: Font.Medium }

                    TapHandler {
                        onTapped: files.folder = "file://" + parent.path
                    }
                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }
        // The way back up, inside a folder.
        Text {
            visible: files.folder.toString() !== "file://" + addView.home
            text: "‹ " + files.parentFolder.toString().split("/").pop()
            color: Theme.accent
            font { family: Theme.font; pixelSize: 12; weight: Font.Medium }

            TapHandler {
                onTapped: files.folder = files.parentFolder
            }
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }

        Grid {
            columns: 4
            columnSpacing: 10
            rowSpacing: 12

            Repeater {
                model: FolderListModel {
                    id: files

                    folder: "file://" + addView.home + "/Pictures"
                    nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.PNG", "*.JPG", "*.JPEG", "*.zip"]
                    showDirsFirst: true
                    showDotAndDotDot: false
                    showHidden: false
                    sortField: FolderListModel.Name
                }

                Column {
                    id: file

                    required property string filePath
                    required property string fileName
                    required property bool fileIsDir
                    readonly property bool zip: /\.zip$/i.test(fileName)
                    // A folder with a wallpaper.json is an adaptive wallpaper.
                    property bool adaptive

                    width: (page.width - 3 * 10) / 4
                    spacing: 4

                    FileView {
                        path: file.fileIsDir ? file.filePath + "/wallpaper.json" : ""
                        printErrors: false
                        onLoaded: file.adaptive = true
                    }

                    Rectangle {
                        width: parent.width
                        height: Math.round(width * 9 / 16)
                        color: fileHover.hovered ? Theme.hoverStrong : Theme.fill
                        border.color: Theme.line
                        clip: true

                        Image {
                            anchors.fill: parent
                            visible: !file.fileIsDir && !file.zip
                            source: visible ? "file://" + file.filePath : ""
                            sourceSize.width: 320
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            visible: file.fileIsDir || file.zip
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            text: file.adaptive || file.zip ? qsTr("Adaptive wallpaper") : qsTr("Folder ›")
                            color: file.adaptive || file.zip ? Theme.textStrong : Theme.textBody
                            font { family: Theme.font; pixelSize: 11; weight: file.adaptive || file.zip ? Font.Medium : Font.Normal }
                        }

                        TapHandler {
                            enabled: !WallpaperSettings.busy
                            onTapped: {
                                page.message = "";
                                if (file.fileIsDir && !file.adaptive) {
                                    files.folder = "file://" + file.filePath;
                                } else {
                                    WallpaperSettings.chooseAdded = true;
                                    WallpaperSettings.add(file.filePath);
                                }
                            }
                        }
                        HoverHandler {
                            id: fileHover
                            cursorShape: Qt.PointingHandCursor
                        }
                    }
                    Text {
                        width: parent.width
                        text: file.fileName
                        elide: Text.ElideMiddle
                        color: Theme.textBody
                        font { family: Theme.font; pixelSize: 11 }
                    }
                }
            }
        }
        Note {
            visible: files.status === FolderListModel.Ready && files.count === 0
            text: qsTr("No pictures or wallpapers in this folder")
        }
    }
}
