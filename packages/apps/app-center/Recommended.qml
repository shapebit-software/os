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
        { id: "chrome", name: "Google Chrome", from: "From Google, on Flathub · Google's terms apply" },
        { id: "chromium", name: "Chromium", from: "From Fedora" },
        { id: "firefox", name: "Firefox", from: "From Mozilla, on Flathub" },
        { id: "epiphany", name: "GNOME Web", from: "From GNOME, on Flathub" },
    ]
    property string browser
    // The recommended apps: { id, name, detail }; and those kept.
    readonly property var apps: [
        { id: "org.gnome.TextEditor", name: "Text Editor", detail: "Plain text and code" },
        { id: "org.gnome.Loupe", name: "Image Viewer", detail: "Loupe" },
        { id: "org.gnome.Papers", name: "Document Viewer", detail: "PDF and other documents" },
        { id: "org.gnome.Showtime", name: "Video Player", detail: "Showtime" },
        { id: "org.gnome.Decibels", name: "Audio Player", detail: "Decibels" },
        { id: "org.gnome.Calculator", name: "Calculator", detail: "GNOME Calculator" },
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
