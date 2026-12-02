# Language

The input language on the shell's bars, the keyboard layouts to switch
between, Settings > Language & Region, and Settings > Keyboard: the package
`shapebit-language`, a shell extension ([extension.qml](extension.qml)). The
clock adds the time's rows to Language & Region
([clock](../clock/README.md)).

[Keyboard](Keyboard.qml) keeps the layouts chosen and the keyboard's
settings, in `~/.config/desktop/language.json`, and gives them to the
compositor ([keyboard.js](keyboard.js)): how keys repeat, the key for
special characters (xkb's Compose), and whether each window keeps its own
layout, which the shell switches to as the window takes the focus, since the
compositor has one layout for all;
[Locales](Locales.qml) changes the system's language through localectl.
