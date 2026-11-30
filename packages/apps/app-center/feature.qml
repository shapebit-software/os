// What the app center adds to the shell (packages/shell/quickshell/services/arrangement/Feature.qml),
// which its package installs as the shell's features/apps.qml, with its QML as
// the module qs.apps beside it: Settings > Apps, to find, install, and remove
// apps, and each app's details, which the Apps panel opens too; and Welcome's
// steps that pick the default browser and the recommended apps.
import QtQuick
import qs.apps
import qs.services

Feature {
    name: "apps"
    sections: [
        // Its page is its own (AppsPage.qml); the row is for the search.
        { id: "apps", name: "Apps", icon: "M2.4 2.4h4.4v4.4H2.4zM9.2 2.4h4.4v4.4H9.2zM2.4 9.2h4.4v4.4H2.4zM9.2 9.2h4.4v4.4H9.2z",
          group: "system", before: "downloads", component: store, wide: true, rows: [
            { label: "Apps", detail: "Find, install, and remove apps", value: "Open", open: () => Features.openSection("apps") },
        ] },
    ]
    pages: ({ "app": { title: "App details", section: "apps", component: details } })
    // The apps' daily updates (flatpak/app-update.timer), in Settings > Updates.
    rows: ({ updates: [{ label: "Apps", detail: "Updated automatically every day", kind: "info" }] })
    welcome: [
        { id: "browser", order: 10, online: true, title: "Choose a browser",
          text: "It's installed for you and opens your links. You can change it later.",
          component: browsers, choices: Recommended.browserChoices, reset: () => Recommended.reset() },
        { id: "apps", order: 20, online: true, title: "Recommended apps",
          text: "These are installed for you. Turn off any you don't want.",
          component: recommended, choices: Recommended.appChoices },
    ]
    // An app's details, from the Apps panel, asking first if to remove it with
    // `confirming`: { id, name, summary, confirming }.
    provides: ({ "app-details": (screen, app) => {
        Apps.open();
        Apps.show(app);
        Settings.open(screen, "apps");
        Features.openPage("app");
    } })

    property Component store: Component {
        AppsPage {
            onOpened: app => {
                Apps.show(app);
                Features.openPage("app");
            }
        }
    }
    property Component details: Component { AppPage {} }
    property Component browsers: Component { RecommendedBrowsers {} }
    property Component recommended: Component { RecommendedApps {} }
}
