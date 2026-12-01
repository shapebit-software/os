// The wallpapers to choose from: the pictures in /usr/share/desktop/backgrounds,
// each named by its file name; the adaptive ones, with Four Seasons by default,
// each a folder of pictures there, named by the folder (adaptive.js); and the
// gradients. Where each person's choice is kept, /var/lib/wallpaper/USER,
// which the login screen reads too. A picture or a folder added is one more
// to choose: its title is its name's words, as "dry-season-africa.jpg" is
// "Dry Season Africa". backgrounds.json lists them all (pictures/build.py).
pragma Singleton
import QtQuick
import Colors
import "tone.js" as Tone
import "adaptive.js" as Adaptive

QtObject {
    // The wallpaper by default, and of whoever has not chosen one.
    readonly property string standard: "four-seasons"
    // The picture in place of one that cannot be shown.
    readonly property string fallback: "pebbles.jpg"
    // The installer's, always: nobody has chosen one there.
    readonly property string installer: "pebbles.jpg"
    readonly property string backgrounds: "/usr/share/desktop/backgrounds"
    // Every picture there, with how light it is (pictures/build.py).
    readonly property string index: backgrounds + "/backgrounds.json"
    // The gradients: a CSS angle, and stops of [position, OKLCH lightness,
    // chroma, hue].
    readonly property var gradients: ({
        "Slate": [160, [[0, 0.42, 0.02, 250], [1, 0.22, 0.015, 250]]],
        "Dune": [170, [[0, 0.82, 0.05, 70], [0.6, 0.62, 0.08, 45], [1, 0.38, 0.05, 30]]],
        "Fjord": [175, [[0, 0.70, 0.05, 220], [0.55, 0.42, 0.07, 210], [1, 0.24, 0.04, 230]]],
        "Moss": [165, [[0, 0.58, 0.06, 140], [1, 0.32, 0.05, 155]]],
    })
    // The folders of the people's choices, each the person's own.
    readonly property string choices: "/var/lib/wallpaper"

    // Whether a name is a picture's, a file name, rather than a gradient's.
    function isPicture(name: string): bool {
        return /\.[a-z]+$/i.test(name);
    }

    // A picture by its name: only a file in the folder, or in one of its
    // folders, an adaptive wallpaper's.
    function picture(name: string): url {
        const path = name.split("/").filter(part => part && part !== "..").slice(-2).join("/");
        return isPicture(name) ? "file://" + backgrounds + "/" + path : "";
    }

    // What a wallpaper is called: its name's words, as a gradient's, or a
    // picture's or a folder's.
    function title(name: string): string {
        return name.split("/").pop().replace(/\.[^.]*$/, "").split(/[-_ ]+/)
            .map(word => word.charAt(0).toUpperCase() + word.slice(1)).join(" ");
    }

    // The adaptive wallpapers of an index (backgrounds.json): { name: [its
    // pictures' file names] }.
    function adaptive(index: var): var {
        return Adaptive.sets(index);
    }

    // What a wallpaper shows at a moment, at a place (placeOf, or null): an
    // adaptive one's picture, "SET/NAME.jpg", or any other as it is.
    function resolve(name: string, index: var, place: var, date: date): string {
        return Adaptive.resolve(name, index, place, date);
    }

    // Where a time zone, such as "Europe/Warsaw", is, by the system's tables
    // of zones: { latitude, longitude, continent }, or null.
    function placeOf(tables: string, zone: string): var {
        return Adaptive.locate(tables, zone);
    }

    // How light a gradient is along each edge: { Top, Bottom, Left, Right },
    // each a luminance (tone.js).
    function gradientLuminances(name: string): var {
        return gradients[name] ? Tone.gradientEdges(gradients[name]) : null;
    }

    // Where dark text and icons read better than light ones, by an edge's
    // luminance: { Top, Bottom, Left, Right }, each true or false (Colors
    // overLight and overDark).
    function lightEdges(luminances: var): var {
        const mark = c => Tone.luminance(c.r, c.g, c.b);
        return Tone.lightEdges(luminances, mark(Colors.overLight.textBody), mark(Colors.overDark.textBody));
    }
}
