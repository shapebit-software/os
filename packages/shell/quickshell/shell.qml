// The shell of ShapeBit Desktop, the frame that extensions add to
// (Extensions.qml): the bars (Shell.qml) with their items and panels, the hot
// corner, Settings, the list of keyboard shortcuts, and what each extension
// shows on every screen, such as the wallpaper and the lock screen; in safe
// mode, only what it needs (Extensions.qml).
pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import Quickshell.Io
import ShapeBit.Translations
import qs.bar
import qs.dialogs
import qs.services
import qs.settings

ShellRoot {
    // A workaround for Qt 6.11 (README): 16 MB of string that keeps the
    // engine's count of unmanaged memory above zero.
    readonly property string ballast: "x".repeat(8 << 20)

    // Keyboard shortcuts reach the shell from the start.
    readonly property string shortcuts: Shortcuts.listOn
    // The shell's words in the person's language from the start: the catalogs
    // load as Translations is first read (packages/language/README.md).
    readonly property string language: Translations.language

    // What extensions show on every screen (Extensions.qml): each surface,
    // made for each screen.
    Instantiator {
        model: Extensions.surfaces

        delegate: Variants {
            required property Component modelData

            model: Quickshell.screens
            delegate: modelData
        }
    }
    // Each bar of Settings.bars, on every screen.
    Instantiator {
        model: Shell.barNames

        delegate: Variants {
            id: bar

            required property string modelData

            // The screens it is on, by its record's `screens`.
            model: Quickshell.screens.filter(s => Shell.onScreen(Shell.bar(bar.modelData), s.name))

            ShellBar {
                name: bar.modelData
            }
        }
    }
    Variants {
        model: Quickshell.screens

        Panels {}
    }
    Variants {
        model: Quickshell.screens

        HotCorner {}
    }
    SettingsWindow {}
    Variants {
        model: Quickshell.screens

        ShortcutsWindow {}
    }
    Variants {
        model: Quickshell.screens

        SafeModeNotice {}
    }

    // Alive, for systemd's watchdog (shapebit-shell.service): from the thread that
    // draws the shell, so a shell that stops answering misses it.
    Timer {
        interval: 5000
        repeat: true
        running: Quickshell.env("NOTIFY_SOCKET") !== ""
        triggeredOnStart: true
        onTriggered: Quickshell.execDetached(["systemd-notify", "WATCHDOG=1"])
    }

    // qs ipc call shell reload: reads every file again, also the modules it
    // imports from elsewhere, such as Themes, keeping the windows; how
    // shapebit-shell.service reloads (make sync). panel NAME opens a panel on the
    // focused screen, as a shortcut does, and an empty name closes it;
    // settings SECTION opens Settings there, or with "" where it was, and
    // closeSettings closes it: for scripts, such as the simulator's shots
    // (tools/dev/simulator), and Settings' entry among the applications.
    IpcHandler {
        target: "shell"

        function reload(): void {
            Quickshell.reload(false);
        }
        function panel(name: string): void {
            if (name)
                Shell.request(name, Shortcuts.focused);
            else
                Shell.close();
        }
        // A section, or one of its pages as SECTION/PAGE.
        function settings(section: string): void {
            const [name, page] = section.split("/");
            Settings.open(name);
            if (page)
                Settings.page = page;
        }
        function closeSettings(): void {
            Settings.close();
        }
    }
}
