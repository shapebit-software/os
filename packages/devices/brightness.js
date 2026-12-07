.pragma library
// The external displays that ddcutil finds and their brightness, read
// through DDC/CI (Brightness.qml). Pure, so that tst_brightness.qml checks it.

// `ddcutil detect --terse`: a block for each display, "Display 1" then its
// "I2C bus: /dev/i2c-6", "DRM connector: card1-DP-1", and "Monitor:
// DEL:DELL P2419H:SERIAL"; one that does not answer is "Invalid display".
// Each { bus, name, model }: the name as the compositor's, such as "DP-1".
function displays(text) {
    return text.split(/\n(?=\S)/).filter(block => /^Display \d+/.test(block)).map(block => {
        const bus = Number((block.match(/I2C bus:\s*\/dev\/i2c-(\d+)/) ?? [])[1]);
        const connector = (block.match(/DRM[ _]connector:\s*(\S+)/) ?? [])[1] ?? "";
        const monitor = (block.match(/Monitor:\s*(.*)/) ?? [])[1] ?? "";
        return { bus, name: connector.replace(/^card\d+-/, ""), model: monitor.split(":")[1]?.trim() ?? "" };
    }).filter(display => Number.isInteger(display.bus));
}

// Lines "BUS VCP 10 C CURRENT MOST", each display's bus before what
// `ddcutil getvcp 10 --brief` prints: the brightness of each bus, from 0 to
// 1; one not read is left out.
function levels(text) {
    const found = {};
    for (const line of text.split("\n")) {
        const match = line.match(/^(\d+) VCP 10 C (\d+) (\d+)/);
        if (match && Number(match[3]) > 0)
            found[match[1]] = Number(match[2]) / Number(match[3]);
    }
    return found;
}
