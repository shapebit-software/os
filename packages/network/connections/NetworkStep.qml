// Welcome's step that joins a network (extension.qml), when the computer was
// offline as Welcome opened: the network panel's Wi-Fi list (WifiList.qml),
// which looks for networks while it shows, or, with no Wi-Fi, a word about
// the cable.
import QtQuick
import Quickshell.Networking
import qs.services

Column {
    spacing: 8

    onVisibleChanged: Connectivity.scan(visible, false)
    Component.onCompleted: Connectivity.scan(visible, false)
    Component.onDestruction: Connectivity.scan(false, false)

    WifiList {
        visible: Networking.wifiEnabled && Connectivity.wifi !== null
        width: parent.width
        listHeight: 240
    }
    Text {
        visible: Connectivity.wifi === null
        text: qsTr("This computer has no Wi-Fi. Plug in a network cable to connect.")
        color: Theme.inkFaint
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }
}
