# Login

The login screen, and the secrets its password unlocks: the package `shapebit-login`.

[SDDM](https://github.com/sddm/sddm) shows the login screen on the first
virtual terminal; its greeter runs in Hyprland, the desktop's compositor, with
its own configuration
([session/compositor.lua](session/compositor.lua)).
Weston, SDDM's usual compositor, shows it without a cursor. The theme, in
[theme](theme), draws
the screen: the date and time, the accessibility and power menus, and the
person who signs in with their password. It lists systemd-homed users, uses
the interface font, `system-ui` ([fonts](../fonts/README.md)), and shows the selected person's
wallpaper ([wallpaper](../wallpaper/README.md)). Who forgot their password signs in with
their recovery key in its place ("Forgot your password?",
[homes](../homes/README.md#recovery-key)), then chooses a new one in Settings.

The screen's parts, such as the avatar, the password field, and the menus,
are the QML module [ShapeBit.Greeter](qml-library/ShapeBit/Greeter), which the lock screen
([lock](../lock/README.md)) shares, so the two look alike.

Signing in starts the desktop session: Hyprland with the ShapeBit shell, run
by UWSM. The login screen offers no other session, since Hyprland's own
entries are removed; without one it says so. Consoles are on the other
virtual terminals (Ctrl+Alt+F3). The
installer medium has no login screen: the installer takes the screen there.

To change the theme, run it in a window on a machine with SDDM:

```bash
QML_IMPORT_PATH=packages/login/qml-library sddm-greeter-qt6 --test-mode --theme packages/login/theme
```
