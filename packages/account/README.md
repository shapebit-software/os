# Account

The person's account, as the shell shows it: the package
`shapebit-account`, a shell extension ([extension.qml](shell-extension/extension.qml)).

The system menu on the bars is the way into Settings, so it cannot be
hidden; the extension provides `settings-entry`, which the shell checks.
[Account](shell-extension/profile/Account.qml) has the person's name, picture, and the system's
name and version; Settings > Account changes the picture, the name, and the
password, the last two through homectl with the person's password.
[Users](shell-extension/users/Users.qml) is Settings > Users, for administrators
([users.js](shell-extension/users/users.js)): it adds a person, with a home that starts at the
least a home has and shares the disk once they sign in, when
[home-sizes](../homes/sizes/home-sizes) finds the room; makes one an administrator (`wheel`) or not, but never the
last administrator not; and removes one with their home, but not oneself.
[RecoveryKey](shell-extension/recovery-key/RecoveryKey.qml) makes the person's recovery key with
[recovery-key](recovery/recovery-key), which opens their home if they forget
their password ([homes](../homes/README.md#recovery-key)), and shows it on
[RecoveryKeyPage](shell-extension/recovery-key/RecoveryKeyPage.qml), Welcome's step and a page of
Settings > Account, to write down, photograph as a QR code, copy, or save to
a USB stick; until they have one, each sign-in brings a notification. Once
they have one, a password change on [PasswordPage](shell-extension/profile/PasswordPage.qml) makes a
new key too, as systemd-homed changes such a home's password only with one,
and shows it there ([RecoveryKeyView](shell-extension/recovery-key/RecoveryKeyView.qml)). A
[KeyKeeper](shell-extension/recovery-key/KeyKeeper.qml) holds a key while it shows, with its QR code,
copying, and saving; Settings > About shows the computer's disk key with the
same view ([about](../about/README.md)).
There is no automatic login: a home opens only with its owner's password.
[Authorization](shell-extension/authorization/Authorization.qml) is the session's polkit agent, and
[AuthorizationPrompt](shell-extension/authorization/AuthorizationPrompt.qml) asks for an administrator's
password. The menu's lock and suspend lock the screen through what provides
`lock`.
