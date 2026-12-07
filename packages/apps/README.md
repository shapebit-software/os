# Apps

Built-in apps, and installing others from Flathub: the package `shapebit-apps`.
Settings > Apps is its own QML, the module `qs.apps` ([app-center/](app-center/)),
which the package installs in the shell's folder with
[extension.qml](app-center/extension.qml); Welcome, in the shell, offers the recommended
apps. The work is done by
[app-catalog](flatpak/app-catalog), [app-install](flatpak/app-install), and
[app-remove](flatpak/app-remove), through the [downloads](../downloads/README.md)
queue, and `app-update.timer` refreshes the catalogue and updates the apps
daily, but not on a metered connection. The Default apps page sets each kind's types in the person's
`mimeapps.list` with `gio mime` ([DefaultApps](app-center/DefaultApps.qml));
an app's page lists what the portals' permission store remembers for it
and whether it starts at sign-in ([AppPermissions](app-center/AppPermissions.qml)).

## Rules

- **Built-in apps are RPMs in the image**, so everyone has the same versions
  and they update and roll back with the system: Files (Nautilus), as GNOME
  publishes no Flatpak of it, and Terminal (Ptyxis), as a terminal belongs
  outside a sandbox. Settings is the shell's. Screenshots and recordings
  belong to the shell, not to an app.
- **Everything else is a Flatpak**, installed per person. Welcome's
  recommended apps ([guide](../../guide/Apps.md)) are on by default.
- **Searches never wait for a download**: they answer from the catalogue
  already there, which the timer keeps fresh; Settings downloads it only when
  there is none yet.
- **Searches run locally**, on the catalogue Flatpak downloads. An app's
  name, summary, description, and keywords show in the person's language
  where Flathub has them in it; its English name still finds it.
- **Browsers** come from Flathub, but Chromium from Fedora's Flatpak
  ([fedora.filter](fedora.filter)). Chrome is Flathub's package, which
  downloads Google's build and checks it.
- **ShapeBit never redistributes a third party's binaries**: they come from
  Flathub or the vendor. Other remotes may come as an advanced, per-person
  option.

## Planned

- A second source in Settings > Apps: ShapeBit's own Flatpak repository
  ([release](../../release/README.md)).
- **Diagnostics**, a built-in app for processes and resources.
- **AppImage**: opening one offers **Run once**, **Add to Apps**, or
  **Cancel**; ShapeBit watches Downloads, Desktop, and added folders,
  recognizes AppImages by content, not name, and asks once per new file.
