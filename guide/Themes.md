# Themes

## Light and dark

**Settings > Appearance > Theme** makes the popovers, panels, and windows, such
as Settings, light or dark:

- **Automatic** follows the wallpaper: light over a light wallpaper, dark over
  a dark one.
- **Light** or **Dark** keeps one always.

Apps follow along: those that support a dark style switch with it.

In **Settings > Bars**, each bar has its own **colors**: the system bar's,
and the dock's, which also color its buttons and the quick actions:

- **Wallpaper**: its text is dark where the wallpaper behind it is light, and
  light where it is dark, so it reads whatever the theme.
- **Theme**: light or dark with the Theme in Appearance.
- **Light** or **Dark**: always that one, such as a dark dock with a light
  theme.

Theme, Light, and Dark use your themes' colors. A bar keeps its background:
with none, its text stands straight on the wallpaper, so choose **Glass** or
**Solid** for it, beside its colors, where the wallpaper makes it hard to
read.

## Choosing a theme

A theme is a set of colors, light or dark. **Light theme** and **Dark
theme**, below the bars' colors, show which ones you use; ShapeBit Light and
ShapeBit Dark are the defaults. Either opens **Themes**:

- Point at a theme to see the whole desktop in it for a moment.
- Click it to use it: a light theme as your Light theme, a dark one as your
  Dark theme.
- **Reset**, beside Light theme or Dark theme, goes back to ShapeBit's.

Your accent color stays your own with any theme.

## Adding your own

Under **Your own**, **+** adds a theme file (`.toml`) and uses it right away.
Point at one of your own and click **×**, then **Delete**, to remove it; if
you were using it, ShapeBit's comes back.

A theme is refused, with the reason, when:

- it isn't a theme file, or it is larger than 64 KB;
- its file name starts with `shapebit-`, which is kept for ShapeBit's own;
- it names a color or a part that doesn't exist;
- its text would be hard to read: main text needs a contrast of at least
  4.5 to 1 against what it is on, as accessibility guidelines ask.

Adding a file with the same name again replaces your earlier version.

## Making a theme

A theme is a small text file. It only needs to say what it changes: every
color it leaves out comes from ShapeBit Light or ShapeBit Dark, whichever
matches its kind. Save this as `sand.toml` and add it:

```toml
version = 1
title = "Sand"
kind = "light"

# Your own colors, by name.
[colors]
sand = "#f3ead8"
paper = "#fbf6ec"
dune = "#e6dac2"
bark = "#4a3b2a"

# The windows, such as Settings.
[window]
background = "sand"
surface = "paper"
surfaceSunken = "dune"
fill = "dune"
textStrong = "bark"

# The popovers that open from the bars: their glass, top to bottom.
[popover]
glassTop = { color = "paper", alpha = 0.95 }
glassBottom = { color = "sand", alpha = 0.93 }
textStrong = "bark"
```

- **`kind`** is `light` or `dark`: whether it is a Light theme or a Dark
  theme.
- **A color** is hex, `"#f3ead8"`, or a name: one of yours under
  `[colors]`, or one of ShapeBit's, such as `grey900`. Add an opacity with
  `{ color = "paper", alpha = 0.95 }`.
- **`extends`** builds on another theme instead of ShapeBit's:
  `extends = "sand"` in a second file takes everything from `sand.toml` that
  it doesn't change. That theme must be added first.
- **`authors`** lists who made it: `authors = ["Your Name"]`.

### What a theme colors

Each part of a theme is a section with its own colors:

| Section | What it colors |
| --- | --- |
| `[window]` | Windows such as Settings: `background`, `surface` (cards and panels), `surfaceSunken` (sidebars, fields), `fill` (tiles, tracks), `hover`, `line`, and the text, from `textStrong` through `textBody`, `textSoft`, and `textMuted` to `textFaint`. |
| `[popover]` | Popovers: `glassTop` and `glassBottom`, `line` (the thin ring), `hover`, `veil` (tiles and fields on the glass), and the text, `textStrong`, `textBody`, `textMuted`, `textFaint`. |
| `[bar]` | The bars, the dock's buttons, and the quick actions: their text, `textStrong` and `textBody`, `fill` (a button whose panel is open), `line`, `surface` (the dock buttons' glass when the dock's colors are Theme, Light, or Dark), and `barSolid` and `barGlass` (a bar's own fill). A light theme's bar text must read on a light wallpaper, a dark theme's on a dark one: where a bar follows the wallpaper, the light theme colors it over light wallpapers and the dark theme over dark ones. |

The full list of colors is in the theme format,
[theme-1.schema.json](https://github.com/shapebit-software/os/blob/main/packages/themes/schema/theme-1.schema.json).
ShapeBit's own themes are good examples to copy from: they are in
`/usr/share/shapebit/themes/builtin`.
