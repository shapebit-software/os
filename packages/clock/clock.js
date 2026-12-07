.pragma library
// How the clock on a bar reads, as Qt's date and time patterns (Time.qml), by
// the region's way of writing dates and the clock's options. Pure, so that
// tst_clock.qml checks it.

// How a locale writes a date on the bar, by its name, such as "de_DE", and
// its short date format, such as "dd.MM.yy": "US", month first; "EU", the
// day with a dot; or "UK", the day, then the month's name.
function regionOf(name, shortFormat) {
    if (name === "en_US" || /^M/.test(shortFormat))
        return "US";
    return /^d+\./.test(shortFormat) ? "EU" : "UK";
}

// The day before the time: the weekday, the date, both, or neither, "".
function datePattern(region, weekday, date) {
    const dates = { "US": "MMM d", "UK": "d MMM", "EU": "d.M." };
    return [weekday ? "ddd" : "", date ? dates[region] ?? dates.UK : ""].filter(p => p).join(" ");
}

// The time, "12-hour" or "24-hour", with or without the seconds.
function timePattern(format, seconds) {
    const minutes = format === "12-hour" ? "h:mm" : "hh:mm";
    return minutes + (seconds ? ":ss" : "") + (format === "12-hour" ? " AP" : "");
}
