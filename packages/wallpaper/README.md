# Wallpaper

The wallpaper: the package `shapebit-wallpaper`, which the shell, the login
screen, and the installer show, and `shapebit-wallpaper-shell`, its shell
extension, which chooses it.

- [backgrounds](backgrounds/): the pictures, the originals, as PNGs: the
  repository [wallpapers](https://github.com/shapebit-software/wallpapers),
  a Git submodule (`git submodule update --init`), which says how to name
  and change them. The build ([pictures](pictures/build.py)) installs each
  as a JPEG of high
  quality in `/usr/share/desktop/backgrounds`, about a sixth of the size,
  with how light each is along its edges (`backgrounds.json`). Each one there
  is a wallpaper to choose, named by its file name, its title the name's
  words: a picture added is one more, with no list to change. Four Seasons
  is the default; Pebbles (`pebbles.jpg`) shows in place of a picture that
  cannot be shown.
- An adaptive wallpaper is a folder there of pictures whose file names say
  when and where each shows, in lowercase words of
  [adaptive.js](Wallpaper/adaptive.js), joined by hyphens, in any order:

  | Criterion | Words |
  | --- | --- |
  | Season | `spring` `summer` `autumn` `winter` |
  | Continent | `africa` `antarctica` `asia` `australia` `europe` `north-america` `south-america` |
  | Area | `north` (Nordic countries, Greenland, Canada, Alaska, Siberia, Mongolia), `desert` (North Africa, the Middle East, Central Asia), `tropics` (Southeast Asia, India, Central America, the Caribbean, the Amazon, tropical Africa, the Pacific islands) |
  | Time of day | `day` `night` |

  such as `four-seasons/europe-winter.png` or `meadow/day.png`. It shows the
  picture that fits the season, the time of day, and the continent where the
  computer is, by its time zone (UTC as Europe; Antarctica as South America
  for a wallpaper without it), looked at each minute; the next fades in
  over a minute. A missing one gives way to the closest: the right season
  first, then the right time of day, then the right area, then the right
  continent: an area's picture, such as `north-winter.png`, shows there in
  place of its continent's. A wallpaper
  uses only the words its pictures have, and one of its pictures can be kept
  instead. A word that is not one of these fails the package's tests.
- [Wallpaper](Wallpaper/): the QML module, in Qt's own folder, with no
  shell needed. [Presets](Wallpaper/Presets.qml) has the folder of the pictures and
  the gradients; [Backdrop](Wallpaper/Backdrop.qml) draws one by name, or a
  picture of the person's own, and Pebbles for anything else;
  [Choice](Wallpaper/Choice.qml) reads a person's choice, for the login
  screen; [Tone](Wallpaper/Tone.qml) measures how light a wallpaper is along
  each edge ([tone.js](Wallpaper/tone.js)), so that the bars' text and icons
  on it are dark over a light one (the shell's Theme.over).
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
