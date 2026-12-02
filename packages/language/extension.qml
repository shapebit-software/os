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
            { label: "Formats", detail: `${Locales.preview()}; apps follow from the next sign-in`, kind: "select",
              options: [["As the system language", ""], ...Locales.installed.map(l => [Locales.nameOf(l), l]).sort((a, b) => a[0].localeCompare(b[0]))],
              selected: Locales.formats, select: l => LanguageSettings.formats = l },
        ] },
        { id: "keyboard", name: "Keyboard", group: "devices", after: "display",
          icon: "M1.5 4h13v8h-13zM4 6.8h1M7.5 6.8h1M11 6.8h1M5 9.4h6", rows: [
            { label: "Keyboards", value: "Manage", open: () => Extensions.openPage("keyboards"),
              detail: `${Keyboard.chosen.map(k => Keyboard.nameOf(k)).join(", ")} · switch with Super+Space` },
            ...(Keyboard.chosen.length > 1 ? [{ label: "Switching", kind: "choice",
              detail: "One keyboard for every window, or each window keeps the one it had",
              options: ["All windows", "Each window"], selected: Keyboard.switching, select: o => LanguageSettings.switching = o }] : []),
            { label: "Typing", kind: "heading" },
            { label: "Repeat delay", detail: `A held key repeats after ${(Keyboard.repeatDelay / 1000).toFixed(1)} s`, kind: "slider",
              value: Keyboard.along(Keyboard.delays, Keyboard.repeatDelay), move: v => LanguageSettings.repeatDelay = Keyboard.between(Keyboard.delays, v) },
            { label: "Repeat speed", detail: `${Keyboard.repeatRate} characters a second`, kind: "slider",
              value: Keyboard.along(Keyboard.rates, Keyboard.repeatRate), move: v => LanguageSettings.repeatRate = Keyboard.between(Keyboard.rates, v) },
            { label: "Special characters key", kind: "select",
              detail: Keyboard.specialKey === "None" ? "A key for characters that the layout lacks: the key, then ' and e, types é"
                  : Keyboard.specialKey === "Right Alt" ? "Right Alt, then ' and e, types é; it no longer types the layout's own characters, such as ą"
                  : `${Keyboard.specialKey}, then ' and e, types é`,
              options: Keyboard.specialKeys.map(k => [k, k]), selected: Keyboard.specialKey, select: k => LanguageSettings.specialKey = k },
            { label: "Keyboard shortcuts", detail: "Every shortcut, as on the keyboard; also Super+/", value: "Show",
              open: () => { Settings.openOn = ""; Shortcuts.run("help"); } },
        ] },
    ]
    pages: ({
        "keyboards": { title: "Keyboards", section: "keyboard", component: keyboards },
    })

    property Component button: Component { LanguageButton {} }
    property Component panel: Component { LanguagePanel { name: "language" } }
    property Component keyboards: Component { KeyboardsPage {} }
}
