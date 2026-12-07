// What the downloads add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/downloads.qml, with
// their QML as the module qs.downloads beside it: Settings > Downloads, the
// one queue of what the desktop downloads and installs, which apps, extras,
// and Welcome put in (Downloads.qml).
pragma Translator: "downloads"
import QtQuick
import qs.downloads
import qs.services

Extension {
    name: "downloads"
    api: 2
    sections: [
        // Its page is its own; the row is for the search.
        { id: "downloads", name: qsTr("Downloads"), group: "system", component: page,
          icon: "M8 2v8.4M4.6 7l3.4 3.4L11.4 7M2.6 13.4h10.8", rows: [
            { label: qsTr("Downloads"), detail: qsTr("What is downloading and installing: apps, browsers, and optional downloads"),
              value: qsTr("Open"), open: () => Extensions.openSection("downloads") },
        ] },
    ]

    property Component page: Component { DownloadsPage {} }
}
