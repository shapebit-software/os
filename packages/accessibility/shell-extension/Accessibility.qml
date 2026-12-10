// What Settings > Accessibility turns on, applied where it works: zoom and
// the color filter in the compositor, sticky, slow, and bounce keys in its
// plugin (keys/), mouse keys and dwell click in its Lua (compositor/compositor.lua), the
// screen reader as a unit of the session, the pointer's size and mono audio
// in the compositor and WirePlumber, and what applications read of them in
// GNOME's settings. It answers the shortcuts (extension.qml) and the
// compositor's events: a dwell click's time, and a window's bell.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.accessibility
import "accessibility.js" as A11y

Singleton {
    id: service

    readonly property string filters: "/usr/share/shapebit/accessibility/filters"
    readonly property var settings: AccessibilitySettings

    // What Settings chooses from (accessibility.js), for the extension,
    // which sits apart from this folder once installed.
    readonly property var zoomLevels: A11y.zoomLevels
    readonly property var filterNames: Object.keys(A11y.filters)
    readonly property var cursorSizes: A11y.cursorSizes
    readonly property var keyDelays: A11y.keyDelays
    readonly property var dwellTimes: A11y.dwellTimes
    readonly property var notificationTimes: A11y.notificationTimes

    function along(levels: var, value: var): real {
        return A11y.along(levels, value);
    }

    function between(levels: var, place: real): var {
        return A11y.between(levels, place);
    }

    function seconds(s: int): string {
        return A11y.seconds(s);
    }

    // A dwell click's time passed, from 0 to 1, and where the pointer
    // rests, in the compositor's coordinates (DwellRing.qml).
    property real dwell
    property point dwellAt
    // The screen flashes (Flash.qml), for a bell or a notification.
    signal flashed

    function run(command: list<string>) {
        Quickshell.execDetached(command);
    }

    function gsettings(schema: string, key: string, value: string) {
        run(["gsettings", "set", schema, key, value]);
    }

    function apply() {
        compositor();
        keys();
        pointer();
        screenReader();
        cursor();
        audio();
    }

    function compositor() {
        Compositor.dispatch(A11y.compositorConfig(settings.zoom, settings.zoomLevel, A11y.filterPath(filters, settings.colorFilter)));
    }

    function keys() {
        Compositor.dispatch(A11y.keysConfig(settings.stickyKeys, settings.slowKeys, settings.slowKeysDelay,
            settings.bounceKeys, settings.bounceKeysDelay));
    }

    function pointer() {
        Compositor.dispatch(A11y.pointerConfig(settings.mouseKeys, settings.dwellClick, settings.dwellTime));
    }

    function screenReader() {
        run(["systemctl", "--user", settings.screenReader ? "start" : "stop", "shapebit-screen-reader.service"]);
        gsettings("org.gnome.desktop.a11y.applications", "screen-reader-enabled", String(settings.screenReader));
        gsettings("org.gnome.desktop.interface", "toolkit-accessibility", String(settings.screenReader));
    }

    function cursor() {
        const size = A11y.cursorSizes[settings.cursorSize] ?? 24;
        run(["hyprctl", "setcursor", Quickshell.env("XCURSOR_THEME") || "Adwaita", String(size)]);
        gsettings("org.gnome.desktop.interface", "cursor-size", String(size));
    }

    function audio() {
        run(["wpctl", "settings", "--save", "node.features.audio.mono", String(settings.monoAudio)]);
    }

    // The shortcuts (compositor/compositor.lua).
    function toggleScreenReader() {
        settings.screenReader = !settings.screenReader;
    }

    function toggleZoom() {
        settings.zoom = !settings.zoom;
    }

    function zoomBy(by: int) {
        if (!settings.zoom) {
            if (by < 0)
                return;
            settings.zoom = true;
            return;
        }
        settings.zoomLevel = A11y.zoomStep(settings.zoomLevel, by);
    }

    function toggleKeyboard() {
        settings.onScreenKeyboard = !settings.onScreenKeyboard;
    }

    // A notification or a bell, as Settings asks.
    function alert() {
        if (settings.flashAlerts)
            flashed();
    }

    Connections {
        target: AccessibilitySettings

        function onScreenReaderChanged() {
            service.screenReader();
        }
        function onZoomChanged() {
            service.compositor();
        }
        function onZoomLevelChanged() {
            service.compositor();
        }
        function onColorFilterChanged() {
            service.compositor();
        }
        function onCursorSizeChanged() {
            service.cursor();
        }
        function onStickyKeysChanged() {
            service.keys();
        }
        function onSlowKeysChanged() {
            service.keys();
        }
        function onSlowKeysDelayChanged() {
            service.keys();
        }
        function onBounceKeysChanged() {
            service.keys();
        }
        function onBounceKeysDelayChanged() {
            service.keys();
        }
        function onMouseKeysChanged() {
            service.pointer();
        }
        function onDwellClickChanged() {
            service.pointer();
        }
        function onDwellTimeChanged() {
            service.pointer();
        }
        function onMonoAudioChanged() {
            service.audio();
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent) {
            if (event.name !== "custom")
                return;
            const read = A11y.compositorEvent(event.data);
            if (read?.kind === "dwell") {
                service.dwellAt = Qt.point(read.x, read.y);
                service.dwell = read.progress >= 1 ? 0 : read.progress;
            } else if (read?.kind === "bell") {
                service.alert();
            }
        }
    }
}
