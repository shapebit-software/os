.pragma library
// The batteries that can stop charging early, as busctl reads them from
// UPower (Battery.qml). Pure, so that tst_battery.qml checks it.

// Each line: a device's path, then busctl's values of its Type,
// ChargeThresholdSupported, and ChargeThresholdEnabled, such as
// "/org/freedesktop/UPower/devices/battery_BAT0 u 2 b true b false".
// Returns the batteries that support it: [{ path, enabled }].
function limits(text) {
    const result = [];
    for (const line of text.split("\n")) {
        const m = line.trim().match(/^(\S+) u (\d+) b (true|false) b (true|false)$/);
        // Type 2 is a battery.
        if (m && m[2] === "2" && m[3] === "true")
            result.push({ path: m[1], enabled: m[4] === "true" });
    }
    return result;
}
