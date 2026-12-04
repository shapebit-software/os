// Apps, as in the demo: the installed applications beside the Apps button, a
// row of ten to a page, with a search field and the pages' arrows and marks. A click, or Enter for the first match, opens an
// application on the current workspace; dragged to a map in the strip, it
// opens there. A right click offers its details and, for a Flatpak, removing
// it, both in Settings > Apps, where an extension shows them (Extensions.provided
// "app-details"). Escape or a click elsewhere closes it.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.controls
import qs.services
import qs.windows

Popout {
    id: panel

    readonly property int perPage: 10
    readonly property list<DesktopEntry> apps: DesktopEntries.applications.values
        .filter(a => !a.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property list<DesktopEntry> results: {
        const query = search.text.trim().toLowerCase();
        return query ? apps.filter(a => a.name.toLowerCase().includes(query)) : apps;
    }
    readonly property int pages: Math.max(1, Math.ceil(results.length / perPage))
    property int page
    readonly property int shownPage: Math.min(page, pages - 1)

    // The application that a right click offered choices for, by id.
    property string offering

    // What shows an application's details, or null.
    readonly property var details: Extensions.provided("app-details")

    // Opens an application's details, asking first if to remove it.
    function manage(app: DesktopEntry, removing: bool) {
        dismissed();
        details(screenName, { id: app.id.replace(/\.desktop$/, ""), name: app.name, summary: app.comment, confirming: removing });
    }

    function launch(app: DesktopEntry) {
        app.execute();
        dismissed();
    }

    name: "apps"

    onVisibleChanged: {
        search.text = "";
        page = 0;
        offering = "";
        if (visible)
            search.forceActiveFocus();
    }

    // As wide as the demo's, or as the screen allows.
    readonly property real frameWidth: Math.min(720, width - 2 * Theme.gap - 12)

    function step(by: int) {
        page = Math.max(0, Math.min(pages - 1, shownPage + by));
    }

    PopoverFrame {
        padding: 0

        Column {
            width: panel.frameWidth

            // The search field, and the pages.
            Item {
                width: parent.width
                height: 46

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    y: 12
                    width: Math.min(320, parent.width - pager.width - 40)
                    height: 32
                    color: Theme.veil(0.06)

                    Icon {
                        anchors.left: parent.left
                        anchors.leftMargin: 11
                        anchors.verticalCenter: parent.verticalCenter
                        height: 13
                        strokeWidth: 1.5
                        capStyle: ShapePath.RoundCap
                        color: Theme.inkFaint
                        strokes: "M2.4 7a4.6 4.6 0 1 0 9.2 0a4.6 4.6 0 1 0-9.2 0zM10.4 10.4L14 14"
                    }
                    TextInput {
                        id: search

                        anchors { left: parent.left; right: parent.right; leftMargin: 33; rightMargin: 10 }
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.ink
                        selectionColor: Theme.accent
                        font { family: Theme.font; pixelSize: Theme.fontSize(13) }
                        clip: true
                        onTextChanged: {
                            panel.page = 0;
                            panel.offering = "";
                        }

                        Keys.onEscapePressed: panel.dismissed()
                        Keys.onReturnPressed: {
                            if (panel.results.length)
                                panel.launch(panel.results[0]);
                        }

                        Text {
                            visible: !search.text
                            text: qsTr("Search apps")
                            color: Theme.inkFaint
                            font: search.font
                        }
                    }
                }

                Row {
                    id: pager

                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    y: 14
                    spacing: 8

                    component Arrow: Rectangle {
                        id: arrow

                        property string strokes
                        property string name
                        property bool enabled_
                        signal clicked

                        width: 28
                        height: 28
                        color: arrowHover.hovered && enabled_ ? Theme.veil(0.07) : "transparent"
                        opacity: enabled_ ? 1 : 0.3

                        Icon {
                            anchors.centerIn: parent
                            height: 10
                            strokeWidth: 2
                            capStyle: ShapePath.SquareCap
                            color: Theme.ink
                            strokes: arrow.strokes
                            directional: true
                        }
                        Press {
                            name: arrow.name
                            enabled: arrow.enabled_
                            onActivated: arrow.clicked()
                        }
                        HoverHandler {
                            id: arrowHover
                            cursorShape: Qt.PointingHandCursor
                        }
                    }

                    Arrow {
                        strokes: "M10 3L5 8l5 5"
                        name: qsTr("Previous page")
                        enabled_: panel.shownPage > 0
                        onClicked: panel.step(-1)
                    }
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: panel.pages

                            Rectangle {
                                required property int index

                                width: index === panel.shownPage ? 18 : 10
                                height: 3
                                color: index === panel.shownPage ? Theme.accent : Theme.veil(0.2)

                                Behavior on width { NumberAnimation { duration: Theme.duration(160) } }

                                Press {
                                    name: `Page ${parent.index + 1}`
                                    checkable: true
                                    checked: parent.index === panel.shownPage
                                    margin: 6
                                    onActivated: panel.page = parent.index
                                }
                            }
                        }
                    }
                    Arrow {
                        strokes: "M6 3l5 5-5 5"
                        name: qsTr("Next page")
                        enabled_: panel.shownPage < panel.pages - 1
                        onClicked: panel.step(1)
                    }
                }
            }

            // The page of applications.
            Item {
                visible: panel.results.length > 0
                width: parent.width
                height: 106

                Row {
                    id: row

                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    y: 10
                    spacing: 2

                    Repeater {
                        model: panel.results.slice(panel.shownPage * panel.perPage,
                            (panel.shownPage + 1) * panel.perPage)

                        Rectangle {
                            id: app

                            required property DesktopEntry modelData

                            width: (panel.frameWidth - 16 - 9 * row.spacing) / 10
                            height: 86
                            color: appHover.hovered ? Theme.veil(0.07) : "transparent"

                            IconImage {
                                y: 10
                                anchors.horizontalCenter: parent.horizontalCenter
                                implicitSize: 38
                                source: Quickshell.iconPath(app.modelData.icon, "application-x-executable")
                            }
                            Text {
                                y: 55
                                // As wide as the tile less its margins: not mirrored.
                                x: 4
                                width: parent.width - 8
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: app.modelData.name
                                color: Theme.ink
                                font { family: Theme.font; pixelSize: Theme.fontSize(11); weight: Font.Medium }
                            }

                            Drag.dragType: Drag.Automatic
                            Drag.supportedActions: Qt.CopyAction
                            Drag.imageSource: Quickshell.iconPath(app.modelData.icon, "application-x-executable")
                            Drag.imageSourceSize: Qt.size(38, 38)
                            Drag.onDragFinished: Dragging.clear()

                            // A click opens it; a right click, the Menu key, or
                            // Shift+F10 offers what can be done with it.
                            Press {
                                name: app.modelData.name
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onActivated: panel.launch(app.modelData)
                                onRightClicked: panel.offering = panel.offering === app.modelData.id || !panel.details ? "" : app.modelData.id
                            }

                            // What a right click offers, over the application.
                            Rectangle {
                                visible: panel.offering === app.modelData.id
                                anchors.fill: parent
                                color: Theme.popoverTop

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    spacing: 10

                                    Repeater {
                                        // Flatpak's exported entries run it.
                                        model: [["Details", false], ...(app.modelData.command[0]?.endsWith("flatpak") ? [["Remove", true]] : [])]

                                        Text {
                                            required property var modelData

                                            width: app.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: modelData[0]
                                            color: modelData[1] ? Theme.danger : Theme.ink
                                            font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }

                                            Press {
                                                name: parent.modelData[0]
                                                onActivated: panel.manage(app.modelData, parent.modelData[1])
                                            }
                                        }
                                    }
                                }
                                // Clicks here don't open the application.
                                // Pointer only: it only holds clicks back.
                                TapHandler {}
                            }
                            // Dragged to a map on the dock, the application
                            // opens there (WorkspaceMap.qml).
                            DragHandler {
                                target: null
                                onActiveChanged: {
                                    if (active) {
                                        Dragging.app = app.modelData;
                                        app.Drag.active = true;
                                    }
                                }
                            }
                            HoverHandler {
                                id: appHover
                                cursorShape: Qt.PointingHandCursor
                            }
                        }
                    }
                }

                WheelHandler {
                    property real lastStep

                    onWheel: event => {
                        const now = Date.now();
                        const delta = event.angleDelta.y || event.angleDelta.x;
                        if (now - lastStep < 350 || Math.abs(delta) < 8)
                            return;
                        lastStep = now;
                        panel.step(delta < 0 ? 1 : -1);
                    }
                }
            }

            Text {
                visible: panel.results.length === 0
                width: parent.width
                topPadding: 18
                bottomPadding: 22
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("No apps match “%1”").arg(search.text.trim())
                color: Theme.inkFaint
                font { family: Theme.font; pixelSize: Theme.fontSize(12) }
            }
        }
    }
}
