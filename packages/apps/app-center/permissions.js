.pragma library
// What an app was allowed and the person remembered, from the portals'
// permission store as `flatpak permission-show APP` lists it, a tab between
// fields: TABLE, OBJECT, APP, PERMISSIONS, DATA (AppPermissions.qml). Pure,
// so that tst_permissions.qml checks it.

// The kinds of permission by their table and object, as people read them;
// notifications have their own row.
var names = {
    "background/background": "Running in the background",
    "devices/camera": "Camera",
    "devices/microphone": "Microphone",
    "devices/speakers": "Speakers",
    "location/location": "Location",
    "screenshot/screenshot": "Screenshots",
    "screencast/screencast": "Screen sharing",
    "remote-desktop/remote-desktop": "Remote control",
    "wallpaper/wallpaper": "Wallpaper",
    "gnome/shortcuts-inhibitor": "Taking all keys",
};

// [{ table, object, name, allowed }], allowed false when the permission says
// no; those of notifications left out.
function parse(text, app) {
    const result = [];
    for (const line of text.split("\n")) {
        const [table, object, id, permissions] = line.split("\t");
        if (!object || id !== app || table === "notifications")
            continue;
        const allowed = !/^(no|NONE|DENIED)$/.test((permissions ?? "").split(",")[0]);
        result.push({ table, object, name: names[`${table}/${object}`] ?? `${table} (${object})`, allowed });
    }
    return result;
}
