// Adaptive wallpapers: which of a wallpaper's states shows now, where the
// computer is. Each state says when it fits, as its manifest has it
// (wallpaper.json, packages/wallpaper/pictures/wallpaper-1.schema.json):
// { season, time, continent, area, sun, clock }, any of them; one without a
// condition fits any. The build writes them to the index (backgrounds.json).
.pragma library

// How much a condition that fits, or does not, counts: the season most, as in
// Four Seasons, then the clock, then the time of day or the sun's height,
// then the area, then the continent, each more than all after it together. A
// winter's day by night is nearer than an autumn's, and a picture of the
// north, in Norway, nearer than one of Europe.
const weights = { season: 16, clock: 8, time: 4, sun: 4, area: 2, continent: 1 };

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

// The conditions now: { continent, area, season, time, sun, minutes }, the
// area "none" for a place in none; sun, the sun's height, and minutes, past
// midnight by the clock. Day while the sun's upper edge is above the
// horizon. Without a place (locate), no continent, area, or sun, the north's
// seasons, and day from 6 to 18 by the clock.
function conditions(date, place) {
    const minutes = date.getHours() * 60 + date.getMinutes();
    if (!place)
        return { continent: null, area: null, season: season(date, 45), sun: null, minutes,
                 time: date.getHours() >= 6 && date.getHours() < 18 ? "day" : "night" };
    const sun = sunElevation(date, place.latitude, place.longitude);
    return {
        continent: place.continent ?? null,
        area: place.area ?? "none",
        season: season(date, place.latitude),
        time: sun > -0.833 ? "day" : "night",
        sun,
        minutes,
    };
}

// Whether a clock's range, ["HH:MM", "HH:MM"], has minutes past midnight in
// it; past midnight when its end is earlier than its start.
function onClock(range, minutes) {
    const at = text => Number(text.slice(0, 2)) * 60 + Number(text.slice(3, 5));
    const from = at(range[0]), to = at(range[1]);
    return from <= to ? minutes >= from && minutes < to : minutes >= from || minutes < to;
}

// A continent no state has gives way to the nearest one that may: few
// wallpapers will have Antarctica.
const nearest = { antarctica: "south-america" };

// The state that fits now best, of a wallpaper's states, each { id, when }.
// A condition that does not fit counts against it, by its weight, and one
// that fits, for it; a state without a condition fits any. The fewest
// misfits come first, then the most fits, then the first in order. A word
// no state fits now does not count: with no night pictures, a day one is as
// good by night as one without the word. An area's state does not fit a
// place in no area ("none"). A clock's range always counts: outside it, a
// state does not show while one without a clock may. Of the states with a
// sun's height, the nearest to the sun's fits, and a height says day or
// night too.
function pick(states, now) {
    if (!states.length)
        return null;
    const near = nearest[now.continent];
    if (near && !states.some(state => state.when?.continent === now.continent))
        now = Object.assign({}, now, { continent: near });
    const suns = states.filter(state => typeof state.when?.sun === "number").map(state => state.when.sun);
    const nearestSun = now.sun !== null && now.sun !== undefined && suns.length
        ? suns.reduce((best, sun) => Math.abs(sun - now.sun) < Math.abs(best - now.sun) ? sun : best) : null;
    // A state's condition, the time of day from the sun's height if it has
    // none of its own.
    const condition = (state, key) => key === "time" && state.when?.time === undefined && typeof state.when?.sun === "number"
        ? (state.when.sun > -0.833 ? "day" : "night") : state.when?.[key];
    const fits = (key, value) => {
        switch (key) {
        case "clock": return onClock(value, now.minutes);
        case "sun": return value === nearestSun;
        default: return value === now[key];
        }
    };
    const counted = Object.keys(weights).filter(key => {
        if (key === "sun")
            return nearestSun !== null;
        if (key === "clock")
            return now.minutes !== undefined;
        return now[key] && (now[key] === "none" || states.some(state => condition(state, key) === now[key]));
    });
    let best = null, bestScore = -Infinity;
    for (const state of states) {
        let misfits = 0, fitting = 0;
        for (const key of counted) {
            const value = condition(state, key);
            if (value === undefined)
                continue;
            if (fits(key, value))
                fitting += weights[key];
            else
                misfits += weights[key];
        }
        // Weights add up to less than 64.
        const score = fitting - 64 * misfits;
        if (score > bestScore) {
            best = state;
            bestScore = score;
        }
    }
    return best;
}

// How far the day has come at a moment, from sunrise, 0, to sunset, 1; or
// null by night. The sun's rise and set are found from its height each
// ten minutes of the day; where it does not set, the day is the clock's.
// Without a place, from 6 to 18 by the clock.
function daylight(date, place) {
    const minutes = date.getHours() * 60 + date.getMinutes();
    if (!place)
        return minutes >= 360 && minutes < 1080 ? (minutes - 360) / 720 : null;
    const midnight = new Date(date.getFullYear(), date.getMonth(), date.getDate());
    const up = m => sunElevation(new Date(midnight.getTime() + m * 60000), place.latitude, place.longitude) > -0.833;
    let rise = null, set = null;
    for (let m = 0; m < 1440; m += 10) {
        if (!up(m) && up(m + 10) && rise === null)
            rise = m + 10;
        if (up(m) && !up(m + 10))
            set = m + 10;
    }
    if (rise === null && set === null)
        return up(minutes) ? minutes / 1440 : null;
    const from = rise ?? 0, to = set !== null && set > from ? set : 1440;
    return minutes >= from && minutes < to ? (minutes - from) / (to - from) : null;
}

// A point along a path of [x, y] points, at t from 0 to 1, by length.
function along(path, t) {
    const lengths = [];
    let total = 0;
    for (let i = 1; i < path.length; i++) {
        const l = Math.hypot(path[i][0] - path[i - 1][0], path[i][1] - path[i - 1][1]);
        lengths.push(l);
        total += l;
    }
    let left = Math.min(1, Math.max(0, t)) * total;
    for (let i = 0; i < lengths.length; i++) {
        if (left <= lengths[i] || i === lengths.length - 1) {
            const f = lengths[i] ? Math.min(1, left / lengths[i]) : 0;
            return [path[i][0] + f * (path[i + 1][0] - path[i][0]), path[i][1] + f * (path[i + 1][1] - path[i][1])];
        }
        left -= lengths[i];
    }
    return path[0];
}

// How much a layer shows as the sun's height goes from one to the other
// of a range: none at the first, all at the second. Without the sun's
// height, by the time of day: all where the range goes down by night, as
// stars do, or up by day.
function fade(range, sun, time) {
    if (sun === null || sun === undefined)
        return (range[1] < range[0]) === (time === "night") ? 1 : 0;
    return Math.min(1, Math.max(0, (sun - range[0]) / (range[1] - range[0])));
}

// Whether each of a layer's conditions fits now: its season, time of day,
// continent, area, or clock.
function fitsAll(when, now) {
    for (const key in when ?? {}) {
        if (key === "clock" ? !onClock(when.clock, now.minutes) : key !== "sun" && when[key] !== now[key])
            return false;
    }
    return true;
}

// How the next state comes in (wallpaper.json's transitions): when the
// person chooses it, as `chosen` says; else, the first of `between` whose
// conditions both states have, such as a clip from day to night, then
// `default`. { style, seconds, video }, the video a file, or "".
function transition(wallpaper, from, to, natural) {
    const transitions = wallpaper?.transitions ?? {};
    const base = Object.assign({ style: "crossfade", seconds: natural ? 60 : 0.4 },
                               natural ? transitions.default : transitions.chosen);
    if (natural && from && to) {
        const fits = (when, state) => Object.keys(when).every(key => JSON.stringify(state.when?.[key]) === JSON.stringify(when[key]));
        const rule = (transitions.between ?? []).find(rule => fits(rule.from, from) && fits(rule.to, to));
        if (rule)
            return { style: rule.style ?? base.style, seconds: rule.seconds ?? base.seconds, video: rule.video ?? "" };
    }
    return { style: base.style, seconds: base.seconds, video: "" };
}

// How a choice's picture changes from one file to the next, as its
// wallpaper's transitions say (transition): the states whose files they are.
function change(index, choice, from, to, natural) {
    const cut = choice.lastIndexOf("/");
    const wallpaper = index?.adaptive?.[choice] ?? (cut > 0 ? index?.adaptive?.[choice.slice(0, cut)] : null);
    const stateOf = file => wallpaper?.states.find(state => state.file === file) ?? null;
    return transition(wallpaper, stateOf(from), stateOf(to), natural);
}

// The system's index (backgrounds.json) with the person's own (mine.json,
// importing/wallpaper-import), whose names begin with "mine/".
function merged(index, mine) {
    const found = { pictures: Object.assign({}, index?.pictures), adaptive: Object.assign({}, index?.adaptive) };
    for (const kind of ["pictures", "adaptive"]) {
        for (const name in mine?.[kind] ?? {})
            found[kind]["mine/" + name] = Object.assign({ mine: true }, mine[kind][name]);
    }
    return found;
}

// What a choice shows now, as a file of the index: a picture's, by its
// name, such as "pebbles" or "mine/beach"; an adaptive wallpaper's state that
// fits now, such as of "four-seasons"; or one of its states kept, such as
// "four-seasons/europe-winter-night" or "mine/meadow/day"; or "" for none
// there is.
function resolve(choice, index, place, date) {
    if (index?.pictures?.[choice])
        return index.pictures[choice].file;
    const wallpaper = index?.adaptive?.[choice];
    if (wallpaper)
        return pick(wallpaper.states, conditions(date, place))?.file ?? "";
    const cut = choice.lastIndexOf("/");
    const kept = cut > 0 ? index?.adaptive?.[choice.slice(0, cut)] : null;
    return kept?.states.find(state => state.id === choice.slice(cut + 1))?.file ?? "";
}
