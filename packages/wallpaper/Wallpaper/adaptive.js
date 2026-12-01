// Adaptive wallpapers: a folder of pictures whose file names say when and
// where each shows, in words of these criteria, such as "winter-night.jpg" or
// "summer-north-america.jpg", and which one shows now, where the computer is.
// A wallpaper uses only the words its pictures have: "day.jpg" and
// "night.jpg" change with the sun alone.
.pragma library

// Each criterion's words, which may be two, and how much a picture that
// matches it, or does not, counts: the season most, as in Four Seasons, then
// the time of day, then the area, then the continent, each more than all
// after it together. A winter's day by night is nearer than an autumn's, and
// a picture of the north, in Norway, nearer than one of Europe.
const criteria = {
    continent: { words: ["africa", "antarctica", "asia", "australia", "europe", "north-america", "south-america"], weight: 1 },
    area: { words: ["north", "desert", "tropics"], weight: 2 },
    time: { words: ["day", "night"], weight: 4 },
    season: { words: ["spring", "summer", "autumn", "winter"], weight: 8 },
};

// The words of a file name, the longest first, so that "north-america" is
// not "north": { criterion: word }.
function wordsOf(stem) {
    const all = [];
    for (const key in criteria)
        all.push(...criteria[key].words.map(word => [key, word]));
    all.sort((a, b) => b[1].length - a[1].length);
    let rest = "-" + stem + "-";
    const found = {};
    for (const [key, word] of all) {
        if (rest.includes("-" + word + "-")) {
            found[key] = found[key] ?? word;
            rest = rest.replace("-" + word + "-", "-");
        }
    }
    return found;
}

// A criterion's word in a file name, such as "north-america" in
// "summer-north-america", or undefined.
function wordOf(stem, key) {
    return wordsOf(stem)[key];
}

// The area of a time zone and its country, where its landscape is not its
// continent's, or null: the north (the Nordic countries, Greenland, Canada,
// Alaska, Siberia, Mongolia); the desert (North Africa and the Sahara,
// Arabia, the Levant, Iraq, Iran, Pakistan, Afghanistan, Central Asia); the
// tropics (Southeast Asia, India, Bangladesh, Sri Lanka, the Maldives,
// Central America, the Caribbean, the Amazon's countries, tropical Africa,
// the Pacific islands, Hawaii, Australia's north).
const areas = {
    north: ["AX", "CA", "FI", "GL", "IS", "MN", "NO", "SE", "SJ"],
    desert: ["AE", "AF", "BH", "DZ", "EG", "EH", "IL", "IQ", "IR", "JO", "KG", "KW", "KZ", "LB", "LY", "MA", "ML", "MR", "NE",
             "OM", "PK", "PS", "QA", "SA", "SD", "SY", "TD", "TJ", "TM", "TN", "UZ", "YE"],
    tropics: [
        // Asia.
        "BD", "BN", "ID", "IN", "KH", "LA", "LK", "MM", "MV", "MY", "PH", "SG", "TH", "TL", "VN",
        // Central America and the Caribbean.
        "AG", "AI", "AW", "BB", "BL", "BQ", "BS", "BZ", "CR", "CU", "CW", "DM", "DO", "GD", "GP", "GT", "HN", "HT", "JM",
        "KN", "KY", "LC", "MF", "MQ", "MS", "NI", "PA", "PR", "SV", "SX", "TC", "TT", "VC", "VG", "VI",
        // The Amazon's countries.
        "BO", "BR", "CO", "EC", "GF", "GY", "PE", "PY", "SR", "VE",
        // Tropical Africa.
        "AO", "BF", "BI", "BJ", "CD", "CF", "CG", "CI", "CM", "DJ", "ER", "ET", "GA", "GH", "GM", "GN", "GQ", "GW", "KE",
        "KM", "LR", "MG", "MU", "MW", "MZ", "NG", "RE", "RW", "SC", "SL", "SN", "SO", "SS", "ST", "TG", "TZ", "UG", "YT", "ZM",
        // The Pacific islands.
        "AS", "CK", "FJ", "FM", "GU", "KI", "MH", "MP", "NC", "NR", "NU", "PF", "PG", "PW", "SB", "TK", "TO", "TV", "VU", "WF", "WS",
    ],
};
// Zones whose area is not their country's.
const zoneAreas = {
    "America/Anchorage": "north", "America/Juneau": "north", "America/Metlakatla": "north", "America/Nome": "north",
    "America/Sitka": "north", "America/Yakutat": "north", "America/Adak": "north",
    "Pacific/Honolulu": "tropics", "Australia/Darwin": "tropics",
};
function area(zone, country) {
    if (zoneAreas[zone])
        return zoneAreas[zone];
    // Siberia, but not Russia west of the Urals.
    if (country === "RU")
        return zone.startsWith("Asia/") ? "north" : null;
    for (const name in areas) {
        if (areas[name].includes(country))
            return name;
    }
    return null;
}

// The continent of a time zone and its country: by the zone's name, such as
// Europe/Warsaw, and the Americas split by country; islands in the Atlantic
// and the Indian Ocean by their country; the Pacific's, Australia's
// (Oceania); Antarctica's, its own. The Etc/GMT±N zones have none.
const southAmerica = ["AR", "BO", "BR", "CL", "CO", "EC", "FK", "GF", "GS", "GY", "PE", "PY", "SR", "UY", "VE"];
const islands = {
    BM: "north-america", US: "north-america",
    CV: "africa", KM: "africa", MG: "africa", MU: "africa", RE: "africa", SC: "africa", SH: "africa", TF: "africa", YT: "africa",
    FO: "europe", IS: "europe", PT: "europe", ES: "europe", SJ: "europe",
    IO: "asia", MV: "asia",
    CC: "australia", CX: "australia",
};
const regions = { Africa: "africa", America: "north-america", Asia: "asia", Australia: "australia", Europe: "europe", Pacific: "australia" };
function continent(zone, country) {
    if (southAmerica.includes(country))
        return "south-america";
    const region = zone.split("/")[0];
    if (region === "Antarctica")
        return "antarctica";
    if (region === "Etc")
        return null;
    return islands[country] && !["Europe", "Asia", "Africa"].includes(region) ? islands[country] : regions[region] ?? null;
}

// Universal time, which no table has: Greenwich's, in Europe. A computer
// that keeps it is often one nobody has set up.
const universal = ["UTC", "Etc/UTC", "Etc/Universal", "Etc/Zulu", "Universal", "Zulu", "GMT", "Etc/GMT", "Etc/Greenwich", "Greenwich"];
const greenwich = { latitude: 51.48, longitude: 0, continent: "europe", area: null };

// Where a time zone is, { latitude, longitude, continent, area }, from the
// system's tables of zones (/usr/share/zoneinfo/zone.tab, then zone1970.tab, which
// leaves out zones it merged, such as Europe/Oslo), whose coordinates are
// ±DDMM±DDDMM or ±DDMMSS±DDDMMSS; for universal time, Greenwich; or null.
function locate(tables, zone) {
    if (universal.includes(zone))
        return greenwich;
    for (const line of tables.split("\n")) {
        const fields = line.split("\t");
        if (fields[2] !== zone)
            continue;
        const match = /^([+-]\d{4,6})([+-]\d{5,7})$/.exec(fields[1] ?? "");
        if (!match)
            return null;
        const degrees = (text, width) => {
            const sign = text[0] === "-" ? -1 : 1;
            const digits = text.slice(1);
            const d = Number(digits.slice(0, width)), m = Number(digits.slice(width, width + 2));
            const s = Number(digits.slice(width + 2) || 0);
            return sign * (d + m / 60 + s / 3600);
        };
        const country = fields[0].split(",")[0];
        return { latitude: degrees(match[1], 2), longitude: degrees(match[2], 3), continent: continent(zone, country), area: area(zone, country) };
    }
    return null;
}

// The season by the calendar's months, December to February winter in the
// north and summer in the south; near the equator, where there is none,
// summer.
function season(date, latitude) {
    if (Math.abs(latitude) < 23.44)
        return "summer";
    const north = ["winter", "winter", "spring", "spring", "spring", "summer",
                   "summer", "summer", "autumn", "autumn", "autumn", "winter"];
    const month = (date.getMonth() + (latitude < 0 ? 6 : 0)) % 12;
    return north[month];
}

// How high the sun is, in degrees, at a moment and a place: the U.S. Naval
// Observatory's approximation, good to a fraction of a degree.
function sunElevation(date, latitude, longitude) {
    const rad = Math.PI / 180;
    const days = date.getTime() / 86400000 - 10957.5;
    const anomaly = (357.529 + 0.98560028 * days) * rad;
    const mean = 280.459 + 0.98564736 * days;
    const ecliptic = (mean + 1.915 * Math.sin(anomaly) + 0.020 * Math.sin(2 * anomaly)) * rad;
    const obliquity = (23.439 - 0.00000036 * days) * rad;
    const ascension = Math.atan2(Math.cos(obliquity) * Math.sin(ecliptic), Math.cos(ecliptic)) / rad;
    const declination = Math.asin(Math.sin(obliquity) * Math.sin(ecliptic));
    const sidereal = (280.46061837 + 360.98564736629 * days) % 360;
    const hourAngle = (sidereal + longitude - ascension) * rad;
    const lat = latitude * rad;
    return Math.asin(Math.sin(lat) * Math.sin(declination)
                     + Math.cos(lat) * Math.cos(declination) * Math.cos(hourAngle)) / rad;
}

// Each criterion's word now: { continent, area, season, time }, the area
// "none" for a place in none. Day while the sun's upper edge is above the
// horizon. Without a place (locate), no continent or area, the north's
// seasons, and day from 6 to 18 by the clock.
function conditions(date, place) {
    if (!place)
        return { continent: null, area: null, season: season(date, 45), time: date.getHours() >= 6 && date.getHours() < 18 ? "day" : "night" };
    return {
        continent: place.continent ?? null,
        area: place.area ?? "none",
        season: season(date, place.latitude),
        time: sunElevation(date, place.latitude, place.longitude) > -0.833 ? "day" : "night",
    };
}

// A continent no picture has gives way to the nearest one that may: few
// wallpapers will have Antarctica.
const nearest = { antarctica: "south-america" };

// The picture that fits the conditions best, of file names. A word that does
// not fit counts against it, by its criterion's weight, and a word that fits,
// for it; a picture without a criterion's word fits any. The fewest misfits
// come first, then the most fits, then the first by name. A criterion that no
// picture fits now does not count: with no night pictures, a "day" one is as
// good by night as one without the word. An area's picture does not fit a
// place in no area ("none").
function pick(names, now) {
    const words = {};
    for (const name of names)
        words[name] = wordsOf(name.replace(/\.[^.]*$/, ""));
    const near = nearest[now.continent];
    if (near && !names.some(name => words[name].continent === now.continent))
        now = Object.assign({}, now, { continent: near });
    const counted = Object.keys(criteria).filter(key => now[key]
        && (now[key] === "none" || names.some(name => words[name][key] === now[key])));
    let best = null, bestScore = -Infinity;
    for (const name of names.slice().sort()) {
        let misfits = 0, fits = 0;
        for (const key of counted) {
            const word = words[name][key];
            if (word === now[key])
                fits += criteria[key].weight;
            else if (word)
                misfits += criteria[key].weight;
        }
        // Weights add up to less than 16.
        const score = fits - 16 * misfits;
        if (score > bestScore) {
            best = name;
            bestScore = score;
        }
    }
    return best;
}

// The adaptive wallpapers in an index of pictures (backgrounds.json), by
// folder: { name: [file names] }.
function sets(index) {
    const found = {};
    for (const path of Object.keys(index ?? {})) {
        const parts = path.split("/");
        if (parts.length === 2)
            (found[parts[0]] = found[parts[0]] ?? []).push(parts[1]);
    }
    for (const name in found)
        found[name].sort();
    return found;
}

// What a wallpaper shows now: an adaptive one's picture, "SET/NAME.jpg", or
// any other as it is.
function resolve(name, index, place, date) {
    const pictures = sets(index)[name];
    return pictures ? name + "/" + pick(pictures, conditions(date, place)) : name;
}
