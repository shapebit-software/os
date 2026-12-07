// What language adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/language.qml, with
// its QML as the module qs.language beside it: the input language on the
// bars, with its panel; Settings > Language & Region, where the clock adds
// the time's rows; Settings > Keyboard, with its keyboards' page; and the
// cover while the shell reloads for a language (LanguageCover.qml).
// Strings are looked up by the name it is installed as (tools/dev/translations).
pragma Translator: "language"
import QtQuick
import qs.language
import qs.services

Extension {
    name: "language"
    api: 2
    surfaces: [cover]
    items: ({
        language: { label: qsTr("Input language"), sample: Keyboard.code || "EN", component: button, panel: panel,
            place: { bar: "system", align: "end", order: 50 } },
    })
    sections: [
        { id: "language", name: qsTr("Language & Region"), group: "personal", after: "assistant",
          icon: "M2 8a6 6 0 1 0 12 0a6 6 0 1 0-12 0zM2 8h12M8 2c-2.2 2.4-2.2 9.6 0 12M8 2c2.2 2.4 2.2 9.6 0 12", rows: [
            { label: qsTr("Language"), detail: qsTr("Yours; the shell changes at once, apps from the next sign-in"),
              kind: "select", options: [[qsTr("As the login screen"), ""], ...Locales.languages.map(l => [Locales.languageName(l), l])],
              selected: Locales.language && Locales.choiceOf(Locales.language),
              select: l => LanguageSettings.language = l },
            { label: qsTr("Formats"), detail: qsTr("%1; apps follow from the next sign-in").arg(Locales.preview()), kind: "select",
              options: [[qsTr("As your language"), ""], ...Locales.formatChoices],
              selected: Locales.formats, select: l => LanguageSettings.formats = l },
            { label: qsTr("Login screen and new people"), detail: qsTr("The language for the whole computer, from the next sign-in; needs an administrator"),
              kind: "select", options: Locales.languages.map(l => [Locales.languageName(l), l]),
              selected: Locales.choiceOf(Locales.system), select: l => Locales.set(l) },
        ] },
        { id: "keyboard", name: qsTr("Keyboard"), group: "devices", after: "display",
          icon: "M1.5 4h13v8h-13zM4 6.8h1M7.5 6.8h1M11 6.8h1M5 9.4h6", rows: [
            { label: qsTr("Keyboards"), value: qsTr("Manage"), open: () => Extensions.openPage("keyboards"),
              detail: qsTr("%1 · switch with Super+Space").arg(Keyboard.chosen.map(k => Keyboard.nameOf(k)).join(", ")) },
            ...(Keyboard.chosen.length > 1 ? [{ label: qsTr("Switching"), kind: "choice",
              detail: qsTr("One keyboard for every window, or each window keeps the one it had"),
              options: [[qsTr("All windows"), "All windows"], [qsTr("Each window"), "Each window"]], selected: Keyboard.switching, select: o => LanguageSettings.switching = o }] : []),
            { label: qsTr("Typing"), kind: "heading" },
            { label: qsTr("Repeat delay"), detail: qsTr("A held key repeats after %1 s").arg(Number(Keyboard.repeatDelay / 1000).toLocaleString(Qt.locale(), "f", 1)), kind: "slider",
              value: Keyboard.along(Keyboard.delays, Keyboard.repeatDelay), move: v => LanguageSettings.repeatDelay = Keyboard.between(Keyboard.delays, v) },
            { label: qsTr("Repeat speed"), detail: qsTr("%L1 characters a second").arg(Keyboard.repeatRate), kind: "slider",
              value: Keyboard.along(Keyboard.rates, Keyboard.repeatRate), move: v => LanguageSettings.repeatRate = Keyboard.between(Keyboard.rates, v) },
            { label: qsTr("Special characters key"), kind: "select",
              detail: Keyboard.specialKey === "None" ? qsTr("A key for characters that the layout lacks: the key, then ' and e, types é")
                  : Keyboard.specialKey === "Right Alt" ? qsTr("Right Alt, then ' and e, types é; it no longer types the layout's own characters, such as ą")
                  : qsTr("%1, then ' and e, types é").arg(Keyboard.specialKey),
              // The keys by the names on them; none, in words.
              options: Keyboard.specialKeys.map(k => [k === "None" ? qsTr("None", "no key") : k, k]), selected: Keyboard.specialKey, select: k => LanguageSettings.specialKey = k },
            { label: qsTr("Keyboard shortcuts"), detail: qsTr("Every shortcut, as on the keyboard; also Super+/"), value: qsTr("Show"),
              open: () => Shortcuts.run("help") },
        ] },
    ]
    pages: ({
        "keyboards": { title: qsTr("Keyboards"), section: "keyboard", component: keyboards },
    })

    property Component button: Component { LanguageButton {} }
    property Component panel: Component { LanguagePanel { name: "language"; section: "keyboard" } }
    property Component keyboards: Component { KeyboardsPage {} }
    property Component cover: Component { LanguageCover {} }
}
