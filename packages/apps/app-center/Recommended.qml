pragma Singleton
import QtQuick
import Quickshell

// What Welcome offers to install from the apps (extension.qml's steps): the
// default browser, none picked at first, and the recommended apps, all from
// Flathub, all kept at first; and what was chosen, for the install step
// (Setup.qml).
Singleton {
    // Each browser: { id, name, from }, as the docs list them; the one picked.
    readonly property var browsers: [
        { id: "chrome", name: "Google Chrome", from: qsTr("From Google, on Flathub · Google's terms apply") },
        { id: "chromium", name: "Chromium", from: qsTr("From Fedora") },
        { id: "firefox", name: "Firefox", from: qsTr("From Mozilla, on Flathub") },
        { id: "epiphany", name: "GNOME Web", from: qsTr("From GNOME, on Flathub") },
    ]
    property string browser
    // The recommended apps: { id, name, detail }; and those kept.
    readonly property var apps: [
        { id: "org.gnome.TextEditor", name: qsTr("Text Editor"), detail: qsTr("Plain text and code") },
        { id: "org.gnome.Loupe", name: qsTr("Image Viewer"), detail: "Loupe" },
        { id: "org.gnome.Papers", name: qsTr("Document Viewer"), detail: qsTr("PDF and other documents") },
        { id: "org.gnome.Showtime", name: qsTr("Video Player"), detail: "Showtime" },
        { id: "org.gnome.Decibels", name: qsTr("Audio Player"), detail: "Decibels" },
        { id: "org.gnome.Calculator", name: qsTr("Calculator"), detail: "GNOME Calculator" },
    ]
    property list<string> kept

    readonly property var browserChoices: browser
        ? [browsers.find(b => b.id === browser)].map(b => ({ kind: "browser", target: b.id, name: b.name, label: b.name }))
        : []
    readonly property var appChoices: apps.filter(a => kept.includes(a.id))
        .map(a => ({ kind: "app", target: a.id, name: a.name, label: a.name }))

    function reset() {
        browser = "";
        kept = apps.map(a => a.id);
    }

    function toggle(id: string) {
        kept = kept.includes(id) ? kept.filter(k => k !== id) : [...kept, id];
    }

    Component.onCompleted: reset()
}
