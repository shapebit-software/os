// What `fwupdmgr get-updates --json` prints, as the updates Settings lists:
// [{ name, version }], the newest release of each device; none when it
// printed nothing usable, as when there are none.
function updates(text) {
    let found;
    try {
        found = JSON.parse(text);
    } catch (e) {
        return [];
    }
    return (found.Devices ?? []).filter(device => (device.Releases ?? []).length)
        .map(device => ({ name: device.Name ?? "", version: device.Releases[0].Version ?? "" }));
}
