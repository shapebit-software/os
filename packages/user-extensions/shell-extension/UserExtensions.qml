// The person's own extensions as the shell has them: what the host says of
// them (extension-host, README.md), over a socket that the shell listens on,
// as the portal's does: every extension there is (catalog), and the state
// of each that runs, its items, panels, and settings; and what the person
// does, which goes back to the extension it is for.
pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "userextensions.js" as Logic
import qs.services

Singleton {
    id: user

    // One for each Wayland display, which the host knows too.
    readonly property string path: `${Quickshell.env("XDG_RUNTIME_DIR")}/shapebit/extensions-${Quickshell.env("WAYLAND_DISPLAY")}.sock`
    // Every extension there is: [{ id, name, version, permissions, state }],
    // state "on", "off", "asks" (for more than it was given), or "broken".
    property var catalog: []
    // Each running one's state, by id: { id, name, items, panels, settings }.
    property var states: ({})
    readonly property var items: Logic.items(states)
    // The host, once it has connected.
    property Socket host: null
    // The open panel of one of them, by "ID/PANEL", or "".
    property string openPanel

    // Tells an extension what the person did.
    function send(id: string, event: var) {
        if (!host)
            return;
        host.write(JSON.stringify({ id: id, event: event }) + "\n");
        host.flush();
    }

    function panelOf(key: string): var {
        return Logic.panel(states, key);
    }

    // An extension's rows as Settings' (userextensions.js).
    function rowsOf(id: string, rows: var): var {
        return Logic.rows(rows, event => send(id, event), controls);
    }

    // A section of Settings for each that has settings.
    readonly property var sections: Logic.sections(states, send, controls)

    // The rows that turn each on and off, in Settings > Extensions.
    function catalogRows(setOn: var): var {
        return Logic.catalogRows(catalog, setOn);
    }

    // What draws the rows that Settings has no control for.
    readonly property var controls: ({ progress: progressRow, image: imageRow, list: listRow })
    property Component progressRow: Component { ProgressRow {} }
    property Component imageRow: Component { ImageRow {} }
    property Component listRow: Component { ListRow {} }

    function read(line: string) {
        let message;
        try {
            message = JSON.parse(line);
        } catch (error) {
            return;
        }
        if (message.catalog) {
            catalog = message.catalog;
        } else if (message.state) {
            states = Object.assign({}, states, { [message.state.id]: message.state });
        } else if (message.gone) {
            const next = Object.assign({}, states);
            delete next[message.gone];
            states = next;
        }
    }

    // An extension's panel opening or closing, which it hears.
    Connections {
        target: Shell

        function onPanelChanged() {
            const open = user.panelOf(Shell.panel) ? Shell.panel : "";
            if (open === user.openPanel)
                return;
            for (const key of [user.openPanel, open].filter(k => k)) {
                const at = key.indexOf("/");
                user.send(key.slice(0, at), { panel: key.slice(at + 1), open: key === open });
            }
            user.openPanel = open;
        }
    }

    // The socket's folder, in the runtime directory, before the socket.
    Process {
        command: ["mkdir", "-p", user.path.substring(0, user.path.lastIndexOf("/"))]
        running: true
        onRunningChanged: {
            if (!running)
                server.active = true;
        }
    }

    SocketServer {
        id: server

        path: user.path
        handler: Socket {
            id: socket

            parser: SplitParser {
                onRead: line => user.read(line)
            }
            onConnectedChanged: {
                if (connected) {
                    user.host = socket;
                } else if (user.host === socket) {
                    user.host = null;
                    user.states = {};
                }
            }
        }
    }
}
