// What the fonts add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/fonts.qml, with its
// QML as the module qs.fonts beside it: in Settings > Appearance, a font for
// each role, and adding a font of one's own.
// Strings are looked up by the name it is installed as (tools/dev/translations).
pragma Translator: "fonts"
import QtQuick
import qs.fonts
import qs.services

Extension {
    name: "fonts"
    api: 2
    readonly property var labels: ({
        ui: [qsTr("Interface"), qsTr("Menus, buttons, and labels of the shell and apps")],
        sansSerif: [qsTr("Sans-serif"), qsTr("Text that asks for sans-serif, such as many web pages")],
        serif: [qsTr("Serif"), qsTr("Text that asks for serif, such as books and articles")],
        monospace: [qsTr("Monospace"), qsTr("Terminals and code")],
    })
    rows: ({ appearance: [
        { label: qsTr("Fonts"), kind: "heading" },
        ...Fonts.roles.map(role => ({
            label: labels[role.key][0], detail: labels[role.key][1], kind: "select",
            options: [[qsTr("Default (%1)").arg(role.system), ""], ...Fonts.families.map(f => [f, f])],
            selected: FontSettings[role.key], select: f => FontSettings[role.key] = f,
            changed: FontSettings.changed(role.key), reset: () => FontSettings.reset(role.key) })),
        { label: qsTr("Add a font"), detail: Fonts.message || qsTr("A font file of your own, for you only; apps see it as they start"),
          kind: "button", action: qsTr("Add…"), run: () => Fonts.choose() },
    ] })
}
