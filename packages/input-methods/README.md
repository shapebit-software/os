# Input methods

Fcitx5 in the session: the package `shapebit-input-methods`. Every key typed
into a text field passes through it: pinyin for Chinese, Mozc for Japanese,
and Hangul for Korean turn what is typed into characters, on this computer.

One list of keyboards, layouts and input methods alike, chosen in Settings >
Keyboard and switched with Super+Space
([Keyboard.qml](../language/shell-extension/Keyboard.qml)): the compositor has each
input method's layout in its place (pinyin's is `us`, Mozc's `jp`, Hangul's
`kr`), so shortcuts and
programs without an input method keep working, and the shell tells Fcitx5
the same list and which entry is active, over D-Bus
(`SetInputMethodGroupInfo`, `SetCurrentIM`). So Fcitx5 has no switching keys
of its own ([fcitx5.conf](fcitx5.conf), its settings for everyone), and all
windows share its state, as they share the compositor's layout.

- [shapebit-input-methods.service](input-methods.service) runs it with the session,
  and starts it when a program first calls it: dbus-broker activates a name
  only through a unit, the alias `dbus-org.fcitx.Fcitx5.service`.
- [environment.conf](environment.conf): Qt and GTK reach it through
  Wayland's text input; X11 programs through XIM.
- Cloud pinyin is off: it would send what is typed to a server.
