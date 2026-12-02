# Wallpaper

The wallpaper: the package `shapebit-wallpaper`, which the shell, the login
screen, and the installer show, and `shapebit-wallpaper-shell`, its shell
extension, which chooses it.

- [backgrounds](backgrounds/): the originals, the repository
  [wallpapers](https://github.com/shapebit-software/wallpapers), a Git
  submodule (`git submodule update --init`), whose README describes them.
  A wallpaper is a **picture**, a PNG or JPEG, or an **adaptive wallpaper**,
  a folder with a `wallpaper.json`: states, each a picture with when it
  fits, by the season, the time of day, the sun's height, the clock, and the
  place, by the time zone. Four Seasons is the default; Pebbles shows in
  place of a picture that cannot be shown, and in the installer.
- [pictures](pictures/): the build ([build.py](pictures/build.py)), which
  checks every wallpaper against the manifest's
  [schema](pictures/wallpaper-1.schema.json), installs each picture in
  `/usr/share/desktop/backgrounds` as a JPEG of high quality, about a sixth of
  the size, with a small preview, and writes the index, `backgrounds.json`:
  every wallpaper, its states, and how light each picture is along its edges.
  A mistake stops the build, saying what is wrong.
- [Wallpaper](Wallpaper/): the QML module, in Qt's own folder, with no
  shell needed. [Presets](Wallpaper/Presets.qml) has where the wallpapers
  and the choices are; [adaptive.js](Wallpaper/adaptive.js) which state fits
  now, where the computer is: the season first, then the clock, then the
  time of day or the sun, then the area, then the continent (UTC as Europe;
  Antarctica as South America for a wallpaper without it), looked at each
  minute; [Backdrop](Wallpaper/Backdrop.qml) draws a file, the next fading
  in over the one shown; [Choice](Wallpaper/Choice.qml) reads a person's
  choice, for the login screen; [Tone](Wallpaper/Tone.qml) measures a
  picture of the person's own ([tone.js](Wallpaper/tone.js)), so that the
  bars' text and icons on it are dark over a light one (the shell's
  Theme.over).
- [choices](choices/): each person's choice is kept in
  `/var/lib/wallpaper/USER`, which their sign-in makes theirs and the login
  screen reads, since their home is locked while they are signed out. The
  folder holds `wallpaper.json` and the copy of a picture of their own.
- [shell](shell/): the extension ([extension.qml](shell/extension.qml)),
  the module `qs.wallpaper`: the wallpaper below every window, its choice in
  Settings > Desktop, and the backdrop it provides as `backdrop`
  (Extensions.provided), such as to Settings and the lock screen.
  [WallpaperSettings](shell/WallpaperSettings.qml) keeps the choice in the
  person's folder.

The login screen shows the selected person's wallpaper; the installer, where
nobody has chosen one, always shows Pebbles.
