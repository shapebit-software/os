# Notifications

The session's notification server and what the shell shows of it: the
package `shapebit-notifications`, a shell extension
([extension.qml](extension.qml)).

[Notifications](Notifications.qml) receives them, keeps them by app, and
decides, by [notifications.js](notifications.js), which show a banner, as
[NotificationsSettings](NotificationsSettings.qml) keeps the person's
choices in `~/.config/desktop/notifications.json`: Do Not Disturb, the
bell, and each application's mode. Banners also wait while an extension
says `quiet`, such as while the screen is shared. The bell's panel shows
the downloads too.
