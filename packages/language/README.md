# Language

The input language on the shell's bars, the keyboard layouts to switch
between, and Settings > Language: the package `shapebit-language`, a shell
extension ([extension.qml](extension.qml)).

[Keyboard](Keyboard.qml) keeps the layouts chosen, in
`~/.config/desktop/language.json`, and gives them to the compositor;
[Locales](Locales.qml) changes the system's language through localectl.
