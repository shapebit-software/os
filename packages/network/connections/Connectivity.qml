// The computer's connections: wired, Wi-Fi, and Bluetooth, each when it has
// them; the Wi-Fi networks and Bluetooth devices that the network panel and
// Settings list (NetworkPanel.qml, ConnectionsPage.qml); and the connection
// agent (session/connection-agent), which joins networks with a password and
// pairs devices, which Quickshell cannot, and asks what NetworkManager and
// BlueZ need, a network's password again or a pairing code, through the
// question dialog (Question.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import qs.services
import qs.portal
import "metered.js" as Metered

Singleton {
    id: connectivity

    // Wired devices by their kernel names; the others without Wi-Fi are
    // virtual, such as bridges and loopback.
    readonly property var wired: Networking.devices.values
        .filter(d => d.type !== DeviceType.Wifi && /^(en|eth)/.test(d.name))
    readonly property bool wiredConnected: wired.some(d => d.connected)
    readonly property WifiDevice wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property WifiNetwork wifiNetwork: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property string wifiDetail: !Networking.wifiEnabled ? qsTr("Off") : wifiNetwork?.name ?? qsTr("Not connected")
    // The networks in reach, with names: the one in use first, then those
    // known, then by signal.
    readonly property var networks: [...(wifi?.networks.values ?? [])].filter(n => n.name)
        .sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))
    // Untyped, since the Bluetooth module does not declare these types to
    // tooling.
    readonly property var adapter: Bluetooth.defaultAdapter // qmllint disable unresolved-type
    readonly property var bluetoothDevice: adapter?.devices.values.find(d => d.connected) ?? null
    readonly property string bluetoothDetail: !adapter?.enabled ? qsTr("Off") : bluetoothDevice?.name ?? qsTr("On")
    // The paired devices, connected first, then those nearby that name
    // themselves.
    readonly property var devices: [...(adapter?.devices.values ?? [])].filter(d => d.paired || d.deviceName)
        .sort((a, b) => (b.paired - a.paired) || (b.connected - a.connected) || a.name.localeCompare(b.name))

    // Whether the network in use asks to sign in on a web page first, as in
    // a hotel or a café: NetworkManager's connectivity is "portal" (2), which
    // its check finds (NetworkManager-config-connectivity-fedora). The page
    // is the check's own address, which the portal turns to its login.
    property bool portal
    readonly property string portalPage: "http://fedoraproject.org/static/hotspot.txt"

    // What came of joining networks and pairing devices, by network name or
    // device path: { busy } while it goes on, then { error } if it failed.
    property var joins: ({})
    property var pairs: ({})

    readonly property string agentPath: "/usr/libexec/desktop/connection-agent"
    // The agent's questions that are open, by its ids.
    property var asked: []

    // The saved Wi-Fi networks by SSID, each { uuid, metered } (metered.js):
    // on a metered one, updates wait (packages/updates, apps/flatpak).
    property var saved: ({})
    function metered(network: WifiNetwork): bool {
        return saved[network.name]?.metered ?? false;
    }
    function setMetered(network: WifiNetwork, on: bool) {
        const uuid = saved[network.name]?.uuid;
        if (!uuid)
            return;
        meterer.command = ["nmcli", "connection", "modify", uuid, "connection.metered", on ? "yes" : "no"];
        meterer.running = true;
    }
    // Reads the saved networks again, as their page shows.
    function readSaved() {
        savedReader.running = true;
    }

    function toggleWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    function toggleBluetooth() {
        if (adapter)
            adapter.enabled = !adapter.enabled;
    }

    // Whether joining the network takes a password: it is secured, and not
    // known, so NetworkManager has none.
    function needsPassword(network: WifiNetwork): bool {
        return !network.known && ![WifiSecurityType.Open, WifiSecurityType.Owe, WifiSecurityType.Unknown]
            .includes(network.security); // qmllint disable unresolved-type
    }

    // Joins a network: with a password through the agent, otherwise as
    // NetworkManager knows it, or open.
    function join(network: WifiNetwork, password: string) {
        if (!password) {
            network.connect();
            return;
        }
        joins = Object.assign({}, joins, { [network.name]: { busy: true } });
        send({ join: network.name, password: password });
    }

    // Pairs a device, then connects it; a paired one connects, or, connected,
    // disconnects.
    function use(device: var) {
        if (device.connected) {
            device.disconnect();
        } else if (device.paired) {
            device.connect();
        } else {
            pairs = Object.assign({}, pairs, { [device.dbusPath]: { busy: true } });
            send({ pair: device.dbusPath });
        }
    }

    // Looks for networks and devices while they are shown.
    function scan(networks: bool, devices: bool) {
        if (wifi)
            wifi.scannerEnabled = networks;
        if (adapter?.enabled && adapter.discovering !== devices)
            adapter.discovering = devices;
    }

    function send(message: var) {
        agent.write(JSON.stringify(message) + "\n");
    }

    function heard(line: string) {
        const message = JSON.parse(line);
        if (message.ask !== undefined) {
            asked = [...asked, message.ask];
            Question.askFor(`agent-${message.ask}`, message, answer => {
                asked = asked.filter(id => id !== message.ask);
                send(Object.assign({ answer: message.ask }, answer));
            });
        } else if (message.cancel !== undefined) {
            asked = asked.filter(id => id !== message.cancel);
            Question.dropped(`agent-${message.cancel}`);
        } else if (message.event) {
            const outcome = message.ok ? {} : { [message.target]: { error: message.reason } };
            if (message.event === "join") {
                const next = Object.assign({}, joins, outcome);
                if (message.ok)
                    delete next[message.target];
                joins = next;
            } else {
                const next = Object.assign({}, pairs, outcome);
                if (message.ok)
                    delete next[message.target];
                pairs = next;
            }
        }
    }

    // It runs as long as the shell; should it end, its questions go, and it
    // starts again.
    Process {
        id: agent

        command: [connectivity.agentPath]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => connectivity.heard(line)
        }
        onRunningChanged: {
            if (running)
                return;
            for (const id of connectivity.asked)
                Question.dropped(`agent-${id}`);
            connectivity.asked = [];
            connectivity.joins = {};
            connectivity.pairs = {};
            restart.start();
        }
    }
    Timer {
        id: restart
        interval: 2000
        onTriggered: agent.running = true
    }

    // The connectivity now, then as it changes: "uint32 2" is the portal.
    Process {
        running: true
        command: ["gdbus", "call", "--system", "--dest", "org.freedesktop.NetworkManager",
            "--object-path", "/org/freedesktop/NetworkManager", "--method", "org.freedesktop.DBus.Properties.Get",
            "org.freedesktop.NetworkManager", "Connectivity"]
        stdout: StdioCollector {
            onStreamFinished: connectivity.portal = /uint32 2\b/.test(text)
        }
    }
    Process {
        id: connectivityWatch

        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "gdbus", "monitor", "--system", "--dest", "org.freedesktop.NetworkManager",
            "--object-path", "/org/freedesktop/NetworkManager"]
        stdout: SplitParser {
            onRead: line => {
                const found = line.match(/'Connectivity': <uint32 (\d)>/);
                if (found)
                    connectivity.portal = found[1] === "2";
            }
        }
        onRunningChanged: {
            if (!running)
                watchAgain.start();
        }
    }
    Timer {
        id: watchAgain
        interval: 5000
        onTriggered: connectivityWatch.running = true
    }

    Process {
        id: savedReader

        command: ["sh", "-c", 'nmcli -t -f UUID,TYPE connection show | while IFS=: read -r uuid type; do '
            + '[ "$type" = 802-11-wireless ] && printf "%s\\t%s\\t%s\\n" "$uuid" "$(nmcli -g connection.metered connection show "$uuid")" '
            + '"$(nmcli -g 802-11-wireless.ssid connection show "$uuid")"; done']
        stdout: StdioCollector {
            onStreamFinished: connectivity.saved = Metered.parse(text)
        }
    }
    Process {
        id: meterer

        onRunningChanged: {
            if (!running)
                savedReader.running = true;
        }
    }
}
