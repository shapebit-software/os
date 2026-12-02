// What language adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/language.qml, with
// its QML as the module qs.language beside it: the input language on the
// bars, with its panel; Settings > Language & Region, where the clock adds
// the time's rows; and Settings > Keyboard, with its keyboards' page.
import QtQuick
import qs.language
import qs.services

Extension {
    name: "language"
    api: 2
    items: ({
        language: { label: "Input language", sample: Keyboard.code || "EN", component: button, panel: panel,
            place: { bar: "system", align: "end", order: 50 } },
    })
    sections: [
        { id: "language", name: "Language & Region", group: "personal", after: "assistant",
          icon: "M2 8a6 6 0 1 0 12 0a6 6 0 1 0-12 0zM2 8h12M8 2c-2.2 2.4-2.2 9.6 0 12M8 2c2.2 2.4 2.2 9.6 0 12", rows: [
            { label: "System language", detail: "For the whole computer, from the next sign-in; needs an administrator",
              kind: "select", options: Locales.installed.map(l => [Locales.nameOf(l), l]).sort((a, b) => a[0].localeCompare(b[0])),
              selected: Locales.system, select: l => Locales.set(l) },
        ] },
        { id: "keyboard", name: "Keyboard", group: "devices", after: "display",
          icon: "M1.5 4h13v8h-13zM4 6.8h1M7.5 6.8h1M11 6.8h1M5 9.4h6", rows: [
            { label: "Keyboards", value: "Manage", open: () => Extensions.openPage("keyboards"),
              detail: `${Keyboard.chosen.map(k => Keyboard.nameOf(k)).join(", ")} · switch with Super+Space` },
        ] },
    ]
    pages: ({
        "keyboards": { title: "Keyboards", section: "keyboard", component: keyboards },
    })

    property Component button: Component { LanguageButton {} }
    property Component panel: Component { LanguagePanel { name: "language" } }
    property Component keyboards: Component { KeyboardsPage {} }
}
