// The shell's settings, its defaults with the person's changes over them,
// kept in ~/.config/desktop/shell.json (SettingsFile.qml): the bars, where
// the items are, the accent, the appearance, the windows' corners, edges,
// and the space between them, and how the quick actions open; and where the
// Settings window is. Extensions keep their own (Extension.qml). The shell
// applies them to itself through Theme, to the compositor when they load
// and change, and the appearance to applications.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../arrangement/bars.js" as Bars
import qs.services

Singleton {
    id: settings

    // Whether Settings is open, its section, with none the first, and its
    // page, or none: where it opens again. They outlive a reload of the
    // shell. And the screen it is on, by name, or "" while it is closed,
    // which SettingsWindow.qml says.
    property alias shown: kept.shown
    property alias section: kept.section
    property alias page: kept.page
    property string openOn
    PersistentProperties {
        id: kept
        reloadableId: "settingsOpen"

        property bool shown
        property string section
        property string page
    }

    // Settings is a window, the shell's only one, which the compositor
    // places and focuses as any other.
    readonly property HyprlandToplevel window: Hyprland.toplevels.values.find(t => t.wayland?.appId === "org.quickshell") ?? null
    readonly property bool active: window !== null && Hyprland.activeToplevel === window

    // Opens Settings at a section, or with "" where it was; open already,
    // it comes to the front.
    function open(section: string) {
        if (section) {
            settings.section = section;
            page = "";
        }
        if (shown && window)
            Compositor.focusWindow(window.address);
        shown = true;
    }
    function close() {
        shown = false;
    }
    // As Super+I: closes it if it is in front, or else brings it there.
    function toggle() {
        if (active)
            close();
        else
            settings.open("");
    }

    // A web page or a folder, in its application.
    function openLink(url: string) {
        Qt.openUrlExternally(url);
    }

    // One of Themes.accents, or "Custom" for `accentHue`.
    property alias accent: adapter.accent
    property alias accentHue: adapter.accentHue
    // One of `gapSizes`, or "Custom" for `gapPixels`: the space between
    // windows, and between the dock and the screen's edge.
    property alias gaps: adapter.gaps
    property alias gapPixels: adapter.gapPixels
    // "Straight" or "Rounded", which rounds the shell's tiles too.
    property alias windowCorners: adapter.windowCorners
    // "None", "Hairline", "Shadow", or "Soft".
    property alias windowDecoration: adapter.windowDecoration
    // The popovers, the panels, and the windows (Theme.darkAppearance):
    // "Automatic", by how light the wallpaper is, "Light", or "Dark".
    property alias appearance: adapter.appearance
    // The themes of the light and the dark appearance, by id (Themes.named):
    // ShapeBit's, the system's, or the person's own.
    property alias lightTheme: adapter.lightTheme
    property alias darkTheme: adapter.darkTheme
    // Less motion on the desktop: the wallpaper keeps still, and changes
    // without clips or styles, a crossfade; the shell's animations and the
    // compositor's end at once (Theme.duration), and applications are asked
    // to do the same.
    property alias reduceMotion: adapter.reduceMotion
    // Settings > Accessibility (packages/accessibility): glass that hides
    // what is behind it, bars with a fill of their own (Theme.solid); the
    // themes with more contrast in place of the chosen ones; and the size of
    // the shell's text, "Default", "Large", or "Larger" (Theme.textScale),
    // which applications get too.
    property alias reduceTransparency: adapter.reduceTransparency
    property alias increaseContrast: adapter.increaseContrast
    property alias textSize: adapter.textSize
    readonly property var textSizes: ({ "Default": 1, "Large": 1.25, "Larger": 1.5 })
    // The bars, by name, each { label, edge, style, fill, size, screens }:
    // what Settings calls it, on which edge of the screen ("Top", "Bottom",
    // "Left", or "Right"), "band" across
    // it or "floating" a gap off it, what fills a band ("None", "Glass", or
    // "Solid"), how deep its items are, in pixels, and on which screens,
    // "all" or "primary" (Shell.qml).
    property alias bars: adapter.bars
    // What the person changed of where the items are: { id: { bar, align,
    // order, hidden, size } } (bars.js).
    property alias items: adapter.items
    // Where the items that do something with a tap, such as the
    // assistant's, go (Shell.corner): "Buttons", on the bars, or "Hot
    // corner".
    property alias quickActions: adapter.quickActions

    // The extensions the shell needs, by name: what locks the screen and the
    // way into Settings, which cannot be turned off and alone load in safe
    // mode (Extensions.qml); only the shell's defaults say, not the person.
    readonly property list<string> essential: store.defaults.essential ?? []

    readonly property var gapSizes: ({ "Tight": 4, "Normal": 10, "Wide": 18 })
    readonly property int gapSize: gaps === "Custom" ? gapPixels : gapSizes[gaps] ?? 10

    // Whether the person changed a setting, and setting them back to their
    // defaults (SettingsFile.qml).
    function changed(key: string): bool {
        return store.changed(key);
    }

    function resetKeys(keys: var) {
        store.reset(keys);
    }

    // Sets every shell setting back to its default.
    function reset() {
        store.reset();
    }

    function apply() {
        Compositor.setGaps(gapSize);
        Compositor.setDecoration(windowCorners, windowDecoration);
        Compositor.setAnimations(!reduceMotion);
        accessibility.restart();
    }

    // Applications follow the appearance through GNOME's color scheme, which
    // the portal hands them; a moment after it settles, such as when the
    // wallpaper is measured at start.
    readonly property bool darkAppearance: Theme.darkAppearance
    onDarkAppearanceChanged: colorScheme.restart()
    Timer {
        id: colorScheme

        interval: 500
        running: true
        onTriggered: {
            Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", "color-scheme",
                                     settings.darkAppearance ? "prefer-dark" : "prefer-light"]);
            // GTK 3 applications follow only the theme's name; their Flatpaks
            // get Adwaita-dark with the apps (packages/apps/flatpak/app-install).
            Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", "gtk-theme",
                                     settings.darkAppearance ? "Adwaita-dark" : "Adwaita"]);
        }
    }

    // What applications read of the accessibility settings, through GNOME's
    // settings, which GTK, the portal (portal/backend), and Qt's GNOME theme
    // follow: animations, high contrast, and the size of text.
    onReduceMotionChanged: {
        Compositor.setAnimations(!reduceMotion);
        accessibility.restart();
    }
    onIncreaseContrastChanged: accessibility.restart()
    onTextSizeChanged: accessibility.restart()
    Timer {
        id: accessibility

        interval: 300
        onTriggered: {
            const set = (schema, key, value) => Quickshell.execDetached(["gsettings", "set", schema, key, value]);
            set("org.gnome.desktop.interface", "enable-animations", String(!settings.reduceMotion));
            set("org.gnome.desktop.a11y.interface", "high-contrast", String(settings.increaseContrast));
            set("org.gnome.desktop.interface", "text-scaling-factor", String(settings.textSizes[settings.textSize] ?? 1));
        }
    }

    onGapSizeChanged: Compositor.setGaps(gapSize)
    onWindowCornersChanged: Compositor.setDecoration(windowCorners, windowDecoration)
    onWindowDecorationChanged: Compositor.setDecoration(windowCorners, windowDecoration)

    SettingsFile {
        id: store

        name: "shell"
        defaultsPath: Quickshell.shellDir + "/defaults.json"
        legacy: "settings"
        migrate: changes => Bars.migrate(changes)
        onLoaded: settings.apply()

        // Each setting's type; its value by default is in the shell's
        // defaults (packages/shell/defaults.json). Quickshell does not
        // declare the adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property string accent
            property int accentHue
            property string gaps
            property int gapPixels
            property string windowCorners
            property string windowDecoration
            property string appearance
            property string lightTheme
            property string darkTheme
            property bool reduceMotion
            property bool reduceTransparency
            property bool increaseContrast
            property string textSize
            property var bars
            property var items
            property string quickActions
        }
    }
}
