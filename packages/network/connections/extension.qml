// What the network adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/network.qml, with its QML
// as the module qs.network beside it: its button on the bars and its panel,
// Settings > Wi-Fi & Network and Bluetooth, each with the page of its networks
// or devices,
// Welcome's step that joins a network, and the connection agent, which joins
// networks with a password and pairs devices (Connectivity.qml).
import QtQuick
import Quickshell.Networking
import qs.network
import qs.services
import qs.welcome

Extension {
    readonly property string icon: "M2.4 6.2a8 8 0 0 1 11.2 0M4.7 8.7a4.9 4.9 0 0 1 6.6 0M7.1 11.6a0.9 0.9 0 1 0 1.8 0a0.9 0.9 0 1 0-1.8 0z"
    readonly property string bluetoothIcon: "M4.6 5.2l6.4 5.4L8 13.4V2.6l3 2.8-6.4 5.4"
    // The connection agent registers with NetworkManager and BlueZ from the
    // start, before they ask.
    readonly property string agent: Connectivity.agentPath

    name: "network"
    api: 2
    sections: [
        { id: "network", name: "Wi-Fi & Network", icon: icon, group: "devices", after: "mouse", rows: [
            ...(Connectivity.wired.length ? [{ label: "Ethernet", detail: "Wired connection",
              value: Connectivity.wiredConnected ? "Connected" : "Disconnected" }] : []),
            ...(Connectivity.wifi ? [{ label: "Wi-Fi", detail: Connectivity.wifiDetail, kind: "toggle",
              on: Networking.wifiEnabled, toggle: () => Connectivity.toggleWifi() }] : []),
            ...(Connectivity.wifi && Networking.wifiEnabled ? [{ label: "Wi-Fi networks",
              detail: "Join, disconnect, or forget networks", value: "Manage", open: () => Extensions.openPage("wifi") }] : []),
        ] },
        // Only where the computer has Bluetooth.
        ...(Connectivity.adapter ? [{ id: "bluetooth", name: "Bluetooth", icon: bluetoothIcon, group: "devices", after: "network", rows: [
            { label: "Bluetooth", detail: Connectivity.bluetoothDetail, kind: "toggle",
              on: Connectivity.adapter.enabled, toggle: () => Connectivity.toggleBluetooth() },
            ...(Connectivity.adapter.enabled ? [{ label: "Bluetooth devices",
              detail: "Pair, connect, or forget devices", value: "Manage", open: () => Extensions.openPage("bluetooth") }] : []),
        ] }] : []),
    ]
    pages: ({
        "wifi": { title: "Wi-Fi networks", section: "network", component: wifiPage },
        "bluetooth": { title: "Bluetooth devices", section: "bluetooth", component: bluetoothPage },
    })
    items: ({ network: { label: "Network", icon: icon, component: barButton, panel: panel,
        place: { bar: "system", align: "end", order: 40 } } })
    welcome: [
        { id: "network", order: 0, title: "Connect to the internet", shown: Setup.startedOffline, component: step,
          text: Setup.online ? "You're connected." : "Join a Wi-Fi network to install a browser. You can do it later from the network panel." },
    ]

    property Component barButton: Component { NetworkBarButton {} }
    property Component panel: Component { NetworkPanel { name: "network" } }
    property Component wifiPage: Component { ConnectionsPage { kind: "wifi" } }
    property Component bluetoothPage: Component { ConnectionsPage { kind: "bluetooth" } }
    property Component step: Component { NetworkStep {} }
}
