# Account

The person's account, as the shell shows it: the package
`shapebit-account`, a shell extension ([extension.qml](extension.qml)).

The system menu on the bars is the way into Settings, so it cannot be
hidden; the extension provides `settings-entry`, which the shell checks.
[Account](Account.qml) has the person's name, picture, and the system's
name and version; Settings > Account changes the picture, the name, and the
password, the last two through homectl with the person's password.
[Users](Users.qml) is Settings > Users, for administrators
([users.js](users.js)): it adds a person, with a home of the room that
updates do not need, as the installer sizes the first, or none when there
is too little; makes one an administrator (`wheel`) or not, but never the
last administrator not; and removes one with their home, but not oneself.
There is no automatic login: a home opens only with its owner's password.
[Authorization](Authorization.qml) is the session's polkit agent, and
[AuthorizationPrompt](AuthorizationPrompt.qml) asks for an administrator's
password. The menu's lock and suspend lock the screen through what provides
`lock`.
