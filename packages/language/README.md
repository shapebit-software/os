# Language

The input language on the shell's bars, the keyboard layouts to switch
between, Settings > Language & Region, and Settings > Keyboard: the package
`shapebit-language`, a shell extension ([extension.qml](extension.qml)). The
clock adds the time's rows to Language & Region
([clock](../clock/README.md)).

[Keyboard](Keyboard.qml) keeps the layouts chosen, in
`~/.config/desktop/language.json`, and gives them to the compositor;
[Locales](Locales.qml) changes the system's language through localectl.
