# Welcome

The first steps of the desktop: the package `shapebit-welcome`, a shell
extension ([extension.qml](shell-extension/extension.qml)).

[Welcome](shell-extension/Welcome.qml) opens with the session until it is finished or
skipped, as [WelcomeSettings](shell-extension/WelcomeSettings.qml) keeps in
`~/.config/shapebit/welcome.json`. Its steps are those that extensions add
(`welcome` in Extension.qml), such as the network's, the browsers' and
apps', and the extras', in their order; what they choose goes in through
the one queue of downloads ([Setup](shell-extension/Setup.qml)), and then come the ways
around the desktop. Closed without having been online, it is offered again
by a notification the first time online after ([SetupReminder](shell-extension/SetupReminder.qml)).
Extensions that add steps import `qs.welcome` for Setup and Require this
package.
