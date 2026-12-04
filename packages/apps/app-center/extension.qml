// What the app center adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/apps.qml, with its QML as
// the module qs.apps beside it: Apps on the bars, which opens the apps to
// start or drag onto a workspace (AppsPanel.qml); Settings > Apps, to find,
// install, and remove apps, and each app's details, which the Apps panel
// opens too; and Welcome's steps that pick the default browser and the
// recommended apps.
pragma Translator: "apps"
import QtQuick
import qs.apps
import qs.services

Extension {
    name: "apps"
    api: 2
    items: ({
        apps: { label: qsTr("Apps"), component: button, panel: panel,
            icon: "M2.5 2.5h4v4h-4zM9.5 2.5h4v4h-4zM2.5 9.5h4v4h-4zM9.5 9.5h4v4h-4z",
            place: { bar: "dock", align: "start", order: 10 } },
    })
    shortcuts: ({ "apps": screen => Shell.request("apps", screen) })
    sections: [
        // Its page is its own (AppsPage.qml); the row is for the search.
        { id: "apps", name: qsTr("Apps"), icon: "M2.4 2.4h4.4v4.4H2.4zM9.2 2.4h4.4v4.4H9.2zM2.4 9.2h4.4v4.4H2.4zM9.2 9.2h4.4v4.4H9.2z",
          group: "system", before: "downloads", component: store, wide: true, rows: [
            { label: qsTr("Apps"), detail: qsTr("Find, install, and remove apps"), value: qsTr("Open"), open: () => Extensions.openSection("apps") },
            { label: qsTr("Default apps"), detail: qsTr("The apps that open links, email, music, videos, photos, and PDFs"),
              value: qsTr("Change"), open: () => Extensions.openPage("default-apps") },
        ] },
    ]
    pages: ({
        "app": { title: qsTr("App details"), section: "apps", component: details },
        // Only the kinds that more than one installed app opens.
        "default-apps": { title: qsTr("Default apps"), section: "apps", rows: DefaultApps.choices.length
            ? DefaultApps.choices.map(k => ({ label: qsTranslate("defaults", k.name), detail: qsTranslate("defaults", k.detail), kind: "select",
                options: k.apps.map(id => [DefaultApps.nameOf(id), id]), selected: k.current,
                select: id => DefaultApps.set(k, id) }))
            : [{ label: qsTr("Nothing to choose"), detail: qsTr("Each kind of file and link has only one app that opens it"), kind: "info" }] },
    })
    // The apps' daily updates (flatpak/app-update.timer), in Settings > Updates.
    rows: ({ updates: [{ label: qsTr("Apps"), detail: qsTr("Updated automatically every day"), kind: "info" }] })
    welcome: [
        { id: "browser", order: 10, online: true, title: qsTr("Choose a browser"),
          text: qsTr("It's installed for you and opens your links. You can change it later."),
          component: browsers, choices: Recommended.browserChoices, reset: () => Recommended.reset() },
        { id: "apps", order: 20, online: true, title: qsTr("Recommended apps"),
          text: qsTr("These are installed for you. Turn off any you don't want."),
          component: recommended, choices: Recommended.appChoices },
    ]
    // An app's details, from the Apps panel, asking first if to remove it with
    // `confirming`: { id, name, summary, confirming }.
    provides: ({ "app-details": (screen, app) => {
        Apps.open();
        Apps.show(app);
        Settings.open(screen, "apps");
        Extensions.openPage("app");
    } })

    property Component store: Component {
        AppsPage {
            onOpened: app => {
                Apps.show(app);
                Extensions.openPage("app");
            }
        }
    }
    property Component details: Component { AppPage {} }
    property Component button: Component {
        AppsButton {
            open: isOpen("apps")
            onClicked: toggle("apps")
        }
    }
    property Component panel: Component { AppsPanel {} }
    property Component browsers: Component { RecommendedBrowsers {} }
    property Component recommended: Component { RecommendedApps {} }
}
