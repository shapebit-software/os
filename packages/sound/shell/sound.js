.pragma library
// The sound devices' profiles, from pw-dump, and the name a stream shows
// (Audio.qml). Pure, so that tst_sound.qml checks it.

// The sound devices that have more than one way to work, such as an HDMI
// output's or a headset's: [{ id, name, profiles: [{ index, name }], current }],
// each profile one that is there now, but "off".
function profiles(dump) {
    const result = [];
    for (const object of dump) {
        const props = object.info?.props ?? {};
        if (object.type !== "PipeWire:Interface:Device" || props["media.class"] !== "Audio/Device")
            continue;
        const params = object.info?.params ?? {};
        const there = (params.EnumProfile ?? []).filter(p => p.name !== "off" && p.available !== "no");
        if (there.length < 2)
            continue;
        result.push({
            id: object.id,
            name: props["device.description"] ?? props["device.nick"] ?? props["device.name"] ?? String(object.id),
            profiles: there.map(p => ({ index: p.index, name: p.description ?? p.name })),
            current: (params.Profile ?? [])[0]?.index ?? -1,
        });
    }
    return result;
}

// What a stream that plays is called: its application's name, or else its
// own.
function streamName(props, description) {
    return props["application.name"] || description || props["media.name"] || "";
}
