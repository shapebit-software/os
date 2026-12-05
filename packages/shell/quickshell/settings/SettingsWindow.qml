// Settings, a window of its own, which the compositor tiles and focuses as
// any other: sections in groups on the left with a search across all of
// them, and the open section's settings on the right (SettingsRow.qml).
// Some settings lead to a page of their own, such as choosing a picture.
// Closed, it is only hidden, and opens again where it was (Settings.qml).
// The close button closes it; Escape goes back from a page and clears the
// search. Tab goes from the search to the sections, where the arrows go
// between them, and on to the open section's settings, which scroll to the
// one that has the keyboard.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.controls
import qs.services

FloatingWindow {
    id: window

    // The open page, or none, such as "wallpaper" or an extension's.
    readonly property string page: Settings.page

    // The shell's own sections: { id, name, icon, rows }, rows as in
    // SettingsRow.qml. Extensions add theirs (Extensions.qml), and rows to
    // these, such as the wallpaper's to Appearance.
    readonly property var ownSections: [
        { id: "appearance", name: qsTr("Appearance"), icon: "M1.8 2.8h12.4v10.4H1.8zM1.8 11l3.6-3.4 3 2.6 2.2-1.8 3.6 2.8M9.6 5.8a1 1 0 1 0 2 0a1 1 0 1 0-2 0z", rows: [
            kept(["accent", "accentHue"], { label: qsTr("Accent color"), detail: qsTr("Focus, selection and toggles"), kind: "swatches" }),
            kept(["appearance"], { label: qsTr("Theme"), detail: qsTr("Popovers, panels, and windows: light or dark by how light the wallpaper is, or always"), kind: "choice",
              options: [[qsTr("Automatic"), "Automatic"], [qsTr("Light"), "Light"], [qsTr("Dark"), "Dark"]], selected: Settings.appearance,
              select: o => Settings.appearance = o }),
        ] },
        { id: "bars", name: qsTr("Bars"), icon: "M1.8 2.8h12.4v10.4H1.8zM1.8 5.4h12.4M4.6 10.6h6.8", rows: [
            kept(["items"], { label: qsTr("Layout"), detail: qsTr("Drag an item to move it, or click it to reorder, resize, or hide it"), kind: "shell" }),
            // The selected item's options, while it is on a bar.
            ...(Shell.find(Shell.editing)?.bar ? Shell.optionsOf(Shell.editing) : []),
            // Each bar's place, size, and fill, then its colors.
            ...[].concat(...Shell.barNames.map(b => Shell.barRows(b).map(row => kept(["bars"], row)).concat([Shell.colorsRow(b)]))),
            kept(["quickActions"], { label: qsTr("Quick actions"), detail: qsTr("Items that do something with a tap, such as the assistant: buttons on the bars, or a hot corner"), kind: "choice",
              options: [[qsTr("Buttons"), "Buttons"], [qsTr("Hot corner"), "Hot corner"]], selected: Settings.quickActions,
              select: o => Settings.quickActions = o }),
        ] },
        // Every extension there is, on or off; those the shell needs stay
        // on. What goes wrong in one is in the journal, not here
        // (desktop-extensions log NAME).
        { id: "extensions", name: qsTr("Extensions"), icon: "M6.5 2.5h3v2a1.5 1.5 0 0 0 3 0v-2h1v11h-11v-11h1v2a1.5 1.5 0 0 0 3 0z", rows:
            Extensions.available.map(name => Extensions.essential.includes(name)
                ? { label: extensionName(name), detail: qsTr("Needed by the shell"), kind: "info" }
                : { label: extensionName(name), kind: "toggle",
                    detail: Extensions.safe ? qsTr("Off in safe mode") : "",
                    on: !Extensions.off.includes(name), toggle: () => Extensions.setOn(name, Extensions.off.includes(name)) }) },
    ]
    // An extension's name as people read it: ShapeBit's own, translated, as an
    // extension that is off says nothing of itself; another's, as its file is named.
    readonly property var extensionNames: ({
        "about": qsTr("About"), "accessibility": qsTr("Accessibility"), "account": qsTr("Account"), "apps": qsTr("Apps"),
        "assistant": qsTr("Assistant"), "capture": qsTr("Screenshots & Recording"), "clock": qsTr("Clock"),
        "devices": qsTr("Devices"), "dictation": qsTr("Dictation"), "downloads": qsTr("Downloads"),
        "extras": qsTr("Optional downloads"), "fonts": qsTr("Fonts"), "language": qsTr("Language & Region"),
        "licenses": qsTr("Licenses"), "lock": qsTr("Lock screen"), "network": qsTr("Network"),
        "notifications": qsTr("Notifications"), "portal": qsTr("App requests"), "sound": qsTr("Sound"),
        "themes": qsTr("Themes"), "tray": qsTr("Tray"), "updates": qsTr("Updates"),
        "user-extensions": qsTr("Your extensions"), "wallpaper": qsTr("Wallpaper"), "welcome": qsTr("Welcome"),
        "windows": qsTr("Windows & Workspaces"),
    })
    function extensionName(name: string): string {
        return extensionNames[name] ?? name.charAt(0).toUpperCase() + name.slice(1);
    }

    // The last rows of Bars, after what extensions add there: every
    // setting of the shell's own, which are the bars', the appearance's, and
    // the windows'.
    readonly property var lastBarsRows: [
        { label: qsTr("Reset bars, appearance, and windows"), detail: qsTr("Back to their defaults; other settings, such as the assistant's, stay"),
          kind: "button", action: qsTr("Reset"), run: () => Settings.reset() },
    ]

    // A row of the shell's settings named, which can set them back to their
    // defaults while any differs (SettingsRow.qml).
    function kept(keys: var, row: var): var {
        return Object.assign(row, {
            changed: keys.some(k => Settings.changed(k)),
            reset: () => Settings.resetKeys(keys),
        });
    }

    // The sidebar's groups, by the names that extensions' sections give
    // (Extension.qml), with the shell's own sections.
    readonly property var ownGroups: ({
        "personal": [],
        "desktop": ["appearance", "bars"],
        "devices": [],
        "system": [],
        // The extensions, and a section for each of the person's own that
        // has settings.
        "extensions": ["extensions"],
    })
    // The shell's own pages that are rows, as a section's.
    readonly property var ownPageRows: ({
    })
    // The shell's own pages: their title, and the section they belong to.
    readonly property var ownPages: ({
    })

    // With what extensions add (Extensions.qml).
    readonly property var sections: Extensions.sections(ownSections).map(s => s.id === "bars"
        ? Object.assign({}, s, { rows: s.rows.concat(lastBarsRows) }) : s)
    readonly property var groups: Extensions.groups(ownGroups)
    // The sidebar's groups of sections, and the sections that are a component
    // of their own, by id: replaced only when they change, as each new list
    // makes the sidebar or the open section again, and the sections change
    // whenever their rows do, such as as Settings opens (README).
    property var sidebarGroups: []
    property var ownComponents: []
    function keep() {
        const components = sections.filter(s => s.component).map(s => s.id);
        if (JSON.stringify(groups) !== JSON.stringify(sidebarGroups))
            sidebarGroups = groups;
        if (JSON.stringify(components) !== JSON.stringify(ownComponents))
            ownComponents = components;
    }
    onGroupsChanged: keep()
    onSectionsChanged: keep()
    readonly property var pageRows: Extensions.pageRows(ownPageRows)
    readonly property var pages: Extensions.pages(ownPages)
    Component.onCompleted: {
        keep();
        Extensions.check({
            sections: ownSections.map(s => s.id),
            groups: Object.keys(ownGroups),
            pages: Object.keys(ownPages).concat(Object.keys(ownPageRows)),
            // The shell's bars (Shell.qml).
            bars: Shell.barNames,
        });
    }

    readonly property string query: search.text.trim().toLowerCase()
    readonly property var section: sections.find(s => s.id === Settings.section) ?? sections[0]
    readonly property var rows: query
        ? [].concat(...sections.map(s => s.rows), ...Object.values(pageRows))
            .filter(r => r.kind !== "heading" && (r.label + " " + (r.detail ?? "")).toLowerCase().includes(query))
        : page ? pageRows[page] ?? [] : section.own || section.component ? [] : section.rows

    // Going to a section or a page ends a search.
    readonly property string place: Settings.section + "/" + page
    onPlaceChanged: search.text = ""

    function show(id: string) {
        search.text = "";
        Settings.page = "";
        Settings.section = id;
    }

    // A narrow tile, such as one of three side by side, has only the
    // sections' icons, and no search, so that the settings keep their room.
    readonly property bool compact: width < 720

    title: qsTr("Settings")
    implicitWidth: 1000
    implicitHeight: 700
    minimumSize: Qt.size(640, 420)
    color: Theme.background
    visible: Settings.shown

    // Closed by the compositor too, such as with Super+Q; the search starts
    // empty each time.
    onVisibleChanged: {
        search.text = "";
        if (!visible) {
            Settings.shown = false;
            return;
        }
        // An extension's section of its own takes the focus itself.
        if (!compact && (!section.component || page))
            search.forceActiveFocus();
    }
    Binding {
        target: Settings
        property: "openOn"
        value: window.visible ? window.screen?.name ?? "" : ""
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (search.text)
                search.text = "";
            else
                Settings.page = "";
        }
    }

    // The sections.
    Rectangle {
        id: sidebar

        // At the start: the right, where the windows mirror.
        anchors.left: parent.left
        width: window.compact ? 56 : 228
        height: parent.height
        color: Theme.surfaceSunken

        Rectangle {
            anchors.right: parent.right
            width: 1
            height: parent.height
            color: Theme.line
        }

        Column {
            id: heading

            visible: !window.compact
            anchors.left: parent.left
            anchors.leftMargin: 10
            y: 18
            width: parent.width - 20
            spacing: 14

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 8
                text: qsTr("Settings")
                color: Theme.textStrong
                font { family: Theme.font; pixelSize: Theme.fontSize(15); weight: Font.DemiBold }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: 2
                width: parent.width - 4
                height: 30
                color: Theme.surface
                border.color: Theme.lineStrong

                Icon {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 12
                    color: Theme.textMuted
                    strokeWidth: 1.5
                    strokes: "M2.4 7a4.6 4.6 0 1 0 9.2 0a4.6 4.6 0 1 0-9.2 0zM10.4 10.4L14 14"
                }
                TextInput {
                    id: search

                    Accessible.role: Accessible.EditableText
                    Accessible.name: qsTr("Find a setting")
                    activeFocusOnTab: true

                    anchors { left: parent.left; right: parent.right; leftMargin: 30; rightMargin: 10 }
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.textStrong
                    selectionColor: Theme.accent
                    font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                    // At the start, as the windows mirror.
                    horizontalAlignment: TextInput.AlignLeft
                    clip: true

                    Text {
                        visible: !search.text
                        width: parent.width
                        horizontalAlignment: Text.AlignLeft
                        text: qsTr("Find a setting")
                        color: Theme.textMuted
                        font: search.font
                    }
                }
            }

        }

        // The groups, which scroll when the screen is too short for them.
        Flickable {
            anchors.left: parent.left
            anchors.leftMargin: 10
            y: heading.visible ? heading.y + heading.height + 14 : 18
            width: parent.width - 20
            height: parent.height - y
            contentHeight: groupList.height + 18
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: groupList

                width: parent.width
                spacing: 14

                Repeater {
                    model: window.sidebarGroups

                    Column {
                        id: group

                        required property var modelData
                        required property int index

                        width: parent.width
                        topPadding: index > 0 ? 14 : 0
                        spacing: 2

                        Rectangle {
                            visible: group.index > 0
                            y: 0
                            width: parent.width
                            height: 1
                            color: Theme.line
                        }

                        Repeater {
                            model: group.modelData

                            Rectangle {
                                id: entry

                                required property string modelData
                                readonly property var section: window.sections.find(s => s.id === modelData)
                                readonly property bool current: !window.query && Settings.section === modelData

                                width: group.width
                                height: 36
                                color: current ? Theme.surface : entryHover.hovered ? Theme.hoverStrong : "transparent"
                                activeFocusOnTab: true
                                Accessible.role: Accessible.PageTab
                                Accessible.name: entry.section.name
                                Accessible.checkable: true
                                Accessible.checked: entry.current
                                Accessible.onPressAction: window.show(entry.modelData)
                                Keys.onSpacePressed: window.show(entry.modelData)
                                Keys.onReturnPressed: window.show(entry.modelData)
                                Keys.onEnterPressed: window.show(entry.modelData)
                                Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
                                Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()

                                FocusRing {
                                    outset: -1
                                }

                                Icon {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 15
                                    color: entry.current ? Theme.textStrong : Theme.textBody
                                    strokes: entry.section.icon
                                }
                                Text {
                                    visible: !window.compact
                                    anchors.left: parent.left
                                    anchors.leftMargin: 35
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: entry.section.name
                                    color: entry.current ? Theme.textStrong : Theme.textBody
                                    font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: entry.current ? Font.DemiBold : Font.Normal }
                                }

                                TapHandler {
                                    onTapped: window.show(entry.modelData)
                                }
                                HoverHandler {
                                    id: entryHover
                                    cursorShape: Qt.PointingHandCursor
                                }
                                // Narrow, its name beside it, toward the settings.
                                Tooltip {
                                    target: entry
                                    edge: entry.LayoutMirroring.enabled ? "Right" : "Left"
                                    hovered: window.compact && entryHover.hovered
                                    text: entry.section.name
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // The open section, or page.
    Item {
        anchors { left: sidebar.right; right: parent.right; top: parent.top; bottom: parent.bottom }

        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 14
            width: 30
            height: 30
            color: closeHover.hovered ? Theme.hover : "transparent"
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Close Settings")
            Accessible.onPressAction: Settings.close()
            Keys.onSpacePressed: Settings.close()
            Keys.onReturnPressed: Settings.close()

            FocusRing {}

            Icon {
                anchors.centerIn: parent
                height: 10
                gridWidth: 8
                gridHeight: 8
                strokeWidth: 1.3
                color: Theme.textBody
                strokes: "M1 1l6 6M7 1l-6 6"
            }

            TapHandler {
                onTapped: Settings.close()
            }
            HoverHandler {
                id: closeHover
                cursorShape: Qt.PointingHandCursor
            }
        }

        Flickable {
            id: settingsContent
            anchors.left: parent.left
            anchors.leftMargin: 36
            y: 62
            // A wide section, such as Apps, has room for more.
            width: Math.min(window.section.wide && !window.query ? 980 : 620, parent.width - 72)
            height: parent.height - y
            contentHeight: content.height + 36
            clip: true

            // The setting that has the keyboard stays in view.
            readonly property Item focused: Window.activeFocusItem
            onFocusedChanged: {
                if (!focused || !content.contains(content.mapFromItem(focused, 0, 0)))
                    return;
                const top = focused.mapToItem(content, 0, 0).y;
                if (top < contentY)
                    contentY = Math.max(0, top - 16);
                else if (top + focused.height > contentY + height)
                    contentY = Math.min(contentHeight - height, top + focused.height - height + 16);
            }

            Column {
                id: content

                width: parent.width
                spacing: 16

                // A page: the way back, and its title.
                Row {
                    visible: window.page !== "" && !window.query
                    spacing: 10

                    Rectangle {
                        width: 26
                        height: 26
                        anchors.verticalCenter: parent.verticalCenter
                        color: backHover.hovered ? Theme.hover : "transparent"
                        activeFocusOnTab: window.page !== ""
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Back")
                        Accessible.onPressAction: Settings.page = ""
                        Keys.onSpacePressed: Settings.page = ""
                        Keys.onReturnPressed: Settings.page = ""

                        FocusRing {}

                        Icon {
                            anchors.centerIn: parent
                            height: 10
                            gridWidth: 10
                            gridHeight: 10
                            strokeWidth: 1.4
                            color: Theme.textBody
                            strokes: "M6.5 2l-3 3 3 3"
                            directional: true
                        }
                        TapHandler {
                            onTapped: Settings.page = ""
                        }
                        HoverHandler {
                            id: backHover
                            cursorShape: Qt.PointingHandCursor
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: window.pages[window.page]?.[0] ?? ""
                        color: Theme.textStrong
                        font { family: Theme.font; pixelSize: Theme.fontSize(15); weight: Font.DemiBold }
                    }
                }

                // Extensions' sections of their own (Extensions.qml).
                Repeater {
                    model: window.ownComponents

                    Loader {
                        id: ownSection

                        required property string modelData

                        // Once shown, it stays as it was, as Settings does.
                        property bool shown

                        visible: window.page === "" && !window.query && window.section.id === modelData
                        active: visible || shown
                        onLoaded: shown = true
                        width: parent.width
                        sourceComponent: window.sections.find(s => s.id === ownSection.modelData)?.component ?? null

                        // One that goes to another list or text shows it from the top.
                        Connections {
                            target: ownSection.item
                            ignoreUnknownSignals: true

                            function onNavigated() {
                                settingsContent.contentY = 0;
                            }
                        }
                    }
                }

                // Extensions' pages of their own (Extensions.qml).
                Repeater {
                    model: Extensions.pageComponents

                    Loader {
                        required property var modelData

                        visible: window.page === modelData.id && !window.query
                        active: visible
                        width: parent.width
                        sourceComponent: modelData.component
                    }
                }

                Rectangle {
                    visible: (window.query || window.page === "" || window.pageRows[window.page] !== undefined) && window.rows.length > 0
                    width: parent.width
                    height: list.height + 2
                    color: Theme.surface
                    border.color: Theme.line

                    Column {
                        id: list

                        anchors.left: parent.left
                        anchors.leftMargin: 1
                        y: 1
                        width: parent.width - 2

                        // Rows are made again only when their number changes;
                        // their values change often, such as the volume.
                        Repeater {
                            model: window.rows.length

                            Column {
                                id: row

                                required property int index

                                width: list.width

                                Rectangle {
                                    visible: row.index > 0
                                    width: parent.width
                                    height: 1
                                    color: Theme.lineSoft
                                }
                                SettingsRow {
                                    width: parent.width
                                    height: implicitHeight
                                    modelData: window.rows[row.index] ?? {}
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: window.query !== "" && window.rows.length === 0
                    width: parent.width
                    horizontalAlignment: Text.AlignLeft
                    text: qsTr("No settings match “%1”").arg(search.text.trim())
                    color: Theme.textMuted
                    font { family: Theme.font; pixelSize: Theme.fontSize(13) }
                }
            }
        }
    }
}
