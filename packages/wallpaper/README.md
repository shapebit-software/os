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
  place of a picture that cannot be shown, and in the installer. Their
  titles, and the words of their states' names, are in English, and the
  shell translates them (`WallpaperSettings.titleOf`); one's own keep theirs.
- [pictures](pictures/): the build ([build.py](pictures/build.py)), which
  checks every wallpaper against the manifest's
  [schema](schema/wallpaper-1.schema.json), installs each picture in
  `/usr/share/shapebit/backgrounds` as a JPEG of high quality, about a sixth of
  the size, with a small preview, and writes the index, `backgrounds.json`:
  every wallpaper, its states, and how light each picture is along its edges.
  A mistake stops the build, saying what is wrong. It takes most of a
  minute, so the Makefile builds into `build/` and builds again only when an
  original or the build changes; installs, such as `make sync`'s, copy that.
- [manifest](schema/): the checks of a wallpaper and its
  [schema](schema/wallpaper-1.schema.json), and the measuring of its
  pictures, which the build and the importing share.
- [importing](importing/): `wallpaper-import`, which adds the person's own
  wallpapers, a picture (up to 50 MB) or an adaptive wallpaper, a folder or
  .zip with a wallpaper.json (up to 500 MB), to their folder, with previews
  and their index, `mine.json`; and removes them. Settings runs it.
- [Wallpaper](qml-library/ShapeBit/Wallpaper/): the QML module, in Qt's own folder, with no
  shell needed. [Presets](qml-library/ShapeBit/Wallpaper/Presets.qml) has where the wallpapers
  and the choices are; [adaptive.js](qml-library/ShapeBit/Wallpaper/adaptive.js) which state fits
  now, where the computer is: the season first, then the clock, then the
  time of day or the sun, then the area, then the continent (UTC as Europe;
  Antarctica as South America for a wallpaper without it), looked at each
  minute, and how the next comes in; [Backdrop](qml-library/ShapeBit/Wallpaper/Backdrop.qml)
  draws a file, the next coming in over the one shown in a style
  (crossfade, dissolve, wipe, blur), or after a clip, which only the
  wallpaper itself plays ([Clip](qml-library/ShapeBit/Wallpaper/Clip.qml), apart, so that only
  it needs Qt Multimedia), a moving state's animation or video over its
  poster ([Loop](qml-library/ShapeBit/Wallpaper/Loop.qml)), playing while the shell lets it
  (WallpaperSettings.motionAllowed, Settings > Accessibility > Reduce motion),
  and an adaptive wallpaper's layers over it,
  moving or fading by the sun ([Layers](qml-library/ShapeBit/Wallpaper/Layers.qml)); [Choice](qml-library/ShapeBit/Wallpaper/Choice.qml) reads a person's
  choice, for the login screen; [Presets](qml-library/ShapeBit/Wallpaper/Presets.qml) tells, by
  how light a picture is along its edges, which the build and importing
  measure ([manifest.py](schema/manifest.py)), where the bars' text and
  icons on it are dark over a light one ([tone.js](qml-library/ShapeBit/Wallpaper/tone.js), the
  shell's Theme.over).
- [choices](choices/): each person's choice is kept in
  `/var/lib/shapebit/wallpaper/USER`, which their sign-in makes theirs and the login
  screen reads, since their home is locked while they are signed out. The
  folder holds `wallpaper.json` and the copy of a picture of their own.
- [shell](shell-extension/): the extension ([extension.qml](shell-extension/extension.qml)),
  the module `qs.wallpaper`: the wallpaper below every window; in Settings >
  Appearance, what it is ([WallpaperRow](shell-extension/WallpaperRow.qml)), and the
  Wallpapers page ([WallpapersPage](shell-extension/WallpapersPage.qml)): the
  adaptive wallpapers and the pictures, the system's and one's own, an
  adaptive one's states by season, time of day, and here, and adding and
  deleting one's own; and the backdrop it provides as `backdrop`
  (Extensions.provided), such as to Settings and the lock screen.
  [WallpaperSettings](shell-extension/WallpaperSettings.qml) keeps the choice, and
  one's own, in the person's folder.

The login screen shows the selected person's wallpaper; the installer, where
nobody has chosen one, always shows Pebbles.
