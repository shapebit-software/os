# Account

The person's account, as the shell shows it: the package
`shapebit-account`, a shell extension ([extension.qml](extension.qml)).

The system menu on the bars is the way into Settings, so it cannot be
hidden; the extension provides `settings-entry`, which the shell checks.
[Account](Account.qml) has the person's name, picture, and the system's
name and version; Settings > Account changes the picture and the password.
[Authorization](Authorization.qml) is the session's polkit agent, and
[AuthorizationPrompt](AuthorizationPrompt.qml) asks for an administrator's
password. The menu's lock and suspend lock the screen through what provides
`lock`.
