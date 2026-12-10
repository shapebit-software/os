// The wallpapers to choose from, in /usr/share/shapebit/backgrounds, as the
// build installs them from the repository wallpapers (pictures/build.py): a
// picture is one, named by its file name, such as "pebbles"; an adaptive
// wallpaper is a folder of states, named by the folder, such as
// "four-seasons", which shows the one that fits now (adaptive.js). Its index,
// backgrounds.json, lists them all, with their titles, their files, their
// previews, and how light each is. Where each person's choice is kept,
// /var/lib/shapebit/wallpaper/USER, which the login screen reads too.
pragma Singleton
import QtQuick
import ShapeBit.Themes
import "tone.js" as Tone
import "adaptive.js" as Adaptive

QtObject {
    // The wallpaper by default, and of whoever has not chosen one.
    readonly property string standard: "four-seasons"
    // The picture in place of one that cannot be shown, and the installer's,
    // always: nobody has chosen one there.
    readonly property string fallback: "pebbles.jpg"
    readonly property string installer: "pebbles.jpg"
    readonly property string backgrounds: "/usr/share/shapebit/backgrounds"
    readonly property string index: backgrounds + "/backgrounds.json"
    // The folders of the people's choices, each the person's own, with their
    // own wallpapers and their index, mine.json (importing/wallpaper-import).
    readonly property string choices: "/var/lib/shapebit/wallpaper"
    // Ours, for the attribution of the index's: the repository wallpapers'
    // one license.
    readonly property string credit: qsTr("ShapeBit wallpapers · %1").arg("CC BY-SA 4.0")

    // A file of the index, such as "four-seasons/europe-winter-day.jpg", or
    // a person's own picture, by its path from /, as a URL; only a file in
    // the folder, or in one of its folders.
    function url(file: string): url {
        if (file.startsWith("/"))
            return "file://" + file;
        const path = file.split("/").filter(part => part && part !== "..").join("/");
        return path ? "file://" + backgrounds + "/" + path : "";
    }

    // What a wallpaper is called, by its name's words, as for a person's own
    // picture; the index has its own wallpapers' titles.
    function title(name: string): string {
        return name.split("/").pop().replace(/\.[^.]*$/, "").split(/[-_ ]+/)
            .map(word => word.charAt(0).toUpperCase() + word.slice(1)).join(" ");
    }

    // What a choice shows at a moment, at a place (placeOf, or null), as a
    // file of the index: a picture's, an adaptive wallpaper's state that fits
    // then, or one of its states kept, such as
    // "four-seasons/europe-winter-night"; or "" for none there is.
    function resolve(choice: string, index: var, place: var, date: date): string {
        return Adaptive.resolve(choice, index, place, date);
    }

    // The conditions now at a place (placeOf, or null): { season, time, … }.
    function now(place: var): var {
        return Adaptive.conditions(new Date(), place);
    }

    // How a choice's picture changes from one file to the next (Backdrop's
    // transition): { style, seconds, video }, as its wallpaper says; when
    // `natural`, by the light and the seasons, else as it is chosen.
    function transition(index: var, choice: string, from: string, to: string, natural: bool): var {
        return Adaptive.change(index, choice, from, to, natural);
    }

    // The system's index with a person's own (mine.json), named "mine/…".
    function merged(index: var, mine: var): var {
        return Adaptive.merged(index, mine);
    }

    // Where a time zone, such as "Europe/Warsaw", is, by the system's tables
    // of zones: { latitude, longitude, continent, area }, or null.
    function placeOf(tables: string, zone: string): var {
        return Adaptive.locate(tables, zone);
    }

    // The marks drawn straight on the wallpaper, which it is measured
    // against: ShapeBit's (Themes), the light theme's bar and the dark one's.
    readonly property var lightMarks: Themes.named("shapebit-light", "").bar
    readonly property var darkMarks: Themes.named("shapebit-dark", "").bar

    // Where dark text and icons read better than light ones, by an edge's
    // luminance: { Top, Bottom, Left, Right }, each true or false, by the
    // marks of the light and the dark theme shown, else ShapeBit's.
    function lightEdges(luminances: var, light: var, dark: var): var {
        const mark = c => Tone.luminance(c.r, c.g, c.b);
        return Tone.lightEdges(luminances, mark((light ?? lightMarks).textBody), mark((dark ?? darkMarks).textBody));
    }

    // Whether the wallpaper is light as a whole, by its edges' luminances:
    // where dark text reads better over it, which the light appearance
    // follows (Theme.lightWallpaper); always by ShapeBit's marks, since the
    // appearance picks the theme.
    function isLight(luminances: var): bool {
        const mark = c => Tone.luminance(c.r, c.g, c.b);
        return Tone.isLight(luminances, mark(lightMarks.textBody), mark(darkMarks.textBody));
    }
}
