.pragma library
// The mice and touchpads in the compositor's terms (Pointer.qml): which
// pointers are touchpads and which are mice, and the settings as the Lua that
// the compositor runs. Pure, so that tst_pointer.qml checks it.

// The touchpads among the pointers' names, as libinput names them.
function touchpads(names) {
    return names.filter(n => /touchpad/i.test(n));
}

// The mice a person plugged in: not a touchpad, not the mouse that a
// touchpad's own chip also reports (named as the touchpad, such as
// "ELAN0670:00 04F3:3150 Mouse"), not a pointing stick, and not a virtual
// pointer, such as one that types or clicks for a program.
function mice(names) {
    const pads = touchpads(names).map(n => n.replace(/\s*touchpad$/i, ""));
    return names.filter(n => !/touchpad|trackpoint|pointing stick|virtual|ydotool|wtype/i.test(n)
        && !pads.some(p => p && n.startsWith(p)));
}

// The settings of every pointer: { primaryButton, mouseSpeed,
// mouseNaturalScroll, tapToClick, touchpadNaturalScroll }.
function config(s) {
    return `function() hl.config({ input = {
        left_handed = ${s.primaryButton === "Right"},
        sensitivity = ${s.mouseSpeed.toFixed(2)},
        natural_scroll = ${s.mouseNaturalScroll},
        touchpad = { tap_to_click = ${s.tapToClick}, natural_scroll = ${s.touchpadNaturalScroll} },
    } }) end`;
}

// Each touchpad's own: its speed, since one speed applies to all the rest,
// and whether it is on, which it is not while a mouse is plugged in if the
// person says so (`withMouse` false). quote makes a Lua string.
function devices(pads, mice, speed, withMouse, quote) {
    const enabled = withMouse || mice.length === 0;
    return pads.map(name => `hl.device({ name = ${quote(name)}, sensitivity = ${speed.toFixed(2)}, enabled = ${enabled} })`).join(" ");
}
