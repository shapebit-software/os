// Adaptive wallpapers (adaptive.js), run with qmltestrunner.
import QtQuick
import QtTest
import "adaptive.js" as Adaptive

TestCase {
    name: "Adaptive"

    readonly property var warsaw: ({ latitude: 52.25, longitude: 21, continent: "europe", area: null })
    readonly property var sydney: ({ latitude: -33.87, longitude: 151.22, continent: "australia", area: null })

    // Lines as the tables of zones have them.
    readonly property string tables: [
        "# comment",
        "PL\t+5215+02100\tEurope/Warsaw",
        "NO\t+5955+01045\tEurope/Oslo",
        "US\t+404251-0740023\tAmerica/New_York\tEastern",
        "BR\t-2332-04637\tAmerica/Sao_Paulo",
        "MX\t+1924-09909\tAmerica/Mexico_City",
        "US\t+211825-1575130\tPacific/Honolulu\tHawaii",
        "NZ\t-3652+17446\tPacific/Auckland",
        "EC\t-0054-08936\tPacific/Galapagos",
        "ES\t+2806-01524\tAtlantic/Canary",
        "CV\t+1455-02331\tAtlantic/Cape_Verde",
        "MU\t-2010+05730\tIndian/Mauritius",
        "MV\t+0410+07330\tIndian/Maldives",
        "JP\t+353916+1394441\tAsia/Tokyo",
        "AU\t-3352+15113\tAustralia/Sydney",
        "KE\t-0117+03649\tAfrica/Nairobi",
        "AQ\t-7750+16636\tAntarctica/McMurdo",
        "CI,BF,GH\t+0519-00402\tAfrica/Abidjan",
        "RU\t+5502+08255\tAsia/Novosibirsk",
        "RU\t+554521+0373704\tEurope/Moscow",
        "SA\t+2438+04643\tAsia/Riyadh",
        "TH\t+1345+10031\tAsia/Bangkok",
        "US\t+611305-1495401\tAmerica/Anchorage",
        "AU\t-1228+13050\tAustralia/Darwin",
        "DE\t+5230+01322\tEurope/Berlin",
    ].join("\n")

    // States as a pattern's file names make them, such as
    // "europe-winter-day.jpg", in the order of their names.
    function state(name: string): var {
        const words = {
            continent: ["africa", "antarctica", "asia", "australia", "europe", "north-america", "south-america"],
            area: ["north", "desert", "tropics"],
            season: ["spring", "summer", "autumn", "winter"],
            time: ["day", "night"],
        };
        const all = [];
        for (const key in words)
            all.push(...words[key].map(word => [key, word]));
        all.sort((a, b) => b[1].length - a[1].length);
        let rest = "-" + name.replace(/\.[^.]*$/, "") + "-";
        const when = {};
        for (const [key, word] of all) {
            if (rest.includes("-" + word + "-")) {
                when[key] = when[key] ?? word;
                rest = rest.replace("-" + word + "-", "-");
            }
        }
        return { id: name, when };
    }
    // The conditions that are words.
    function words(now: var): var {
        return { continent: now.continent, area: now.area, season: now.season, time: now.time };
    }
    function pick(names: var, now: var): string {
        return Adaptive.pick(names.slice().sort().map(state), now)?.id ?? "";
    }

    function test_a_zone_is_where_the_table_says() {
        compare(Adaptive.locate(tables, "Europe/Warsaw"), warsaw);
        const york = Adaptive.locate(tables, "America/New_York");
        fuzzyCompare(york.latitude, 40.714, 0.001);
        fuzzyCompare(york.longitude, -74.006, 0.001);
        compare(Adaptive.locate(tables, "Mars/Olympus"), null);
    }

    function test_a_zone_is_on_its_continent() {
        const on = zone => Adaptive.locate(tables, zone).continent;
        compare(on("Europe/Oslo"), "europe");
        compare(on("America/New_York"), "north-america");
        compare(on("America/Mexico_City"), "north-america");
        compare(on("America/Sao_Paulo"), "south-america");
        compare(on("Pacific/Galapagos"), "south-america");
        compare(on("Pacific/Honolulu"), "north-america");
        compare(on("Pacific/Auckland"), "australia");
        compare(on("Australia/Sydney"), "australia");
        compare(on("Atlantic/Canary"), "europe");
        compare(on("Atlantic/Cape_Verde"), "africa");
        compare(on("Indian/Mauritius"), "africa");
        compare(on("Indian/Maldives"), "asia");
        compare(on("Asia/Tokyo"), "asia");
        compare(on("Africa/Nairobi"), "africa");
        compare(on("Africa/Abidjan"), "africa");
        compare(on("Antarctica/McMurdo"), "antarctica");
    }

    function test_seasons_turn_over_in_the_south() {
        compare(Adaptive.season(new Date(2026, 0, 15), 52), "winter");
        compare(Adaptive.season(new Date(2026, 3, 15), 52), "spring");
        compare(Adaptive.season(new Date(2026, 6, 15), 52), "summer");
        compare(Adaptive.season(new Date(2026, 9, 15), 52), "autumn");
        compare(Adaptive.season(new Date(2026, 0, 15), -34), "summer");
        compare(Adaptive.season(new Date(2026, 6, 15), -34), "winter");
    }

    function test_near_the_equator_it_is_summer() {
        compare(Adaptive.season(new Date(2026, 0, 15), 1.3), "summer");
        compare(Adaptive.season(new Date(2026, 6, 15), -6), "summer");
    }

    function test_the_sun_is_highest_at_noon_in_summer() {
        // Warsaw's solar noon at the June solstice, about 10:36 UTC: 90°
        // less the latitude, plus the sun's 23.44°.
        fuzzyCompare(Adaptive.sunElevation(new Date(Date.UTC(2026, 5, 21, 10, 36)), 52.25, 21), 61.2, 1);
        // Its midnight, below the horizon.
        fuzzyCompare(Adaptive.sunElevation(new Date(Date.UTC(2026, 5, 21, 22, 36)), 52.25, 21), -14.3, 1);
        // In December, lower: 90 - 52.25 - 23.44.
        fuzzyCompare(Adaptive.sunElevation(new Date(Date.UTC(2026, 11, 21, 10, 36)), 52.25, 21), 14.3, 1);
    }

    function test_day_and_night_by_the_sun() {
        compare(words(Adaptive.conditions(new Date(Date.UTC(2026, 11, 21, 11, 0)), warsaw)), { continent: "europe", area: "none", season: "winter", time: "day" });
        // Dark before five in Warsaw's December.
        compare(Adaptive.conditions(new Date(Date.UTC(2026, 11, 21, 16, 0)), warsaw).time, "night");
        // The same moment is a summer morning in Sydney.
        compare(words(Adaptive.conditions(new Date(Date.UTC(2026, 11, 21, 20, 0)), sydney)), { continent: "australia", area: "none", season: "summer", time: "day" });
    }

    function test_without_a_place_the_clock_decides() {
        const now = Adaptive.conditions(new Date(2026, 6, 1, 12, 0), null);
        compare(words(now), { continent: null, area: null, season: "summer", time: "day" });
        compare(now.minutes, 720);
        compare(Adaptive.conditions(new Date(2026, 6, 1, 23, 0), null).time, "night");
    }

    function test_the_picture_that_matches_most() {
        const all = ["spring-day.jpg", "spring-night.jpg", "winter-day.jpg", "winter-night.jpg"];
        compare(pick(all, { season: "winter", time: "night" }), "winter-night.jpg");
        compare(pick(all, { season: "spring", time: "day" }), "spring-day.jpg");
    }

    function test_a_missing_picture_gives_way_to_the_right_season() {
        // No summer night: a summer day, not a winter night.
        const some = ["summer-day.jpg", "winter-day.jpg", "winter-night.jpg"];
        compare(pick(some, { season: "summer", time: "night" }), "summer-day.jpg");
        // A winter's night with only a winter's day: that, not autumn.
        const four = ["europe-autumn.jpg", "europe-spring.jpg", "europe-summer.jpg", "europe-winter-day.jpg"];
        compare(pick(four, { continent: "europe", season: "winter", time: "night" }), "europe-winter-day.jpg");
    }

    function test_a_wallpaper_uses_only_its_words() {
        compare(pick(["day.jpg", "night.jpg"], { season: "autumn", time: "night" }), "night.jpg");
        compare(pick(["autumn.jpg", "spring.jpg"], { season: "autumn", time: "night" }), "autumn.jpg");
    }

    function test_a_zone_is_in_its_area() {
        const at = zone => Adaptive.locate(tables, zone).area;
        compare(at("Europe/Oslo"), "north");
        compare(at("Asia/Novosibirsk"), "north");
        compare(at("Europe/Moscow"), null);
        compare(at("America/Anchorage"), "north");
        compare(at("Asia/Riyadh"), "desert");
        compare(at("Asia/Bangkok"), "tropics");
        compare(at("America/Sao_Paulo"), "tropics");
        compare(at("Pacific/Honolulu"), "tropics");
        compare(at("Australia/Darwin"), "tropics");
        compare(at("Australia/Sydney"), null);
        compare(at("Europe/Warsaw"), null);
    }

    function test_an_area_comes_before_its_continent() {
        const pictures = ["europe-winter.jpg", "north-america-winter.jpg", "north-winter.jpg"];
        // Norway: the north's, not Europe's or North America's.
        compare(pick(pictures, { continent: "europe", area: "north", season: "winter", time: "day" }), "north-winter.jpg");
        // Germany, in no area: Europe's.
        compare(pick(pictures, { continent: "europe", area: "none", season: "winter", time: "day" }), "europe-winter.jpg");
        // Canada, without a picture of the north: North America's.
        compare(pick(["europe-winter.jpg", "north-america-winter.jpg"], { continent: "north-america", area: "north", season: "winter", time: "day" }),
                "north-america-winter.jpg");
        // But the season first: the north in summer, Europe's summer.
        compare(pick(["europe-summer.jpg", "north-winter.jpg"], { continent: "europe", area: "north", season: "summer", time: "day" }),
                "europe-summer.jpg");
    }

    function test_without_night_pictures_a_day_one_is_as_good_by_night() {
        // Norway on a summer's night: the north's day, not Europe's.
        const pictures = ["europe-summer.jpg", "north-summer-day.jpg"];
        compare(pick(pictures, { continent: "europe", area: "north", season: "summer", time: "night" }), "north-summer-day.jpg");
        // With a night picture of the north, that.
        const night = pictures.concat(["north-summer-night.jpg"]);
        compare(pick(night, { continent: "europe", area: "north", season: "summer", time: "night" }), "north-summer-night.jpg");
    }

    function test_an_area_picture_by_day_does_not_show_outside_its_area() {
        // Buenos Aires at noon, in no area: South America's, though it has no
        // "day" and the desert's has.
        const pictures = ["desert-summer-day.jpg", "south-america-summer.jpg", "tropics-summer-day.jpg"];
        compare(pick(pictures, { continent: "south-america", area: "none", season: "summer", time: "day" }), "south-america-summer.jpg");
        // São Paulo, in the tropics: the tropics'.
        compare(pick(pictures, { continent: "south-america", area: "tropics", season: "summer", time: "day" }), "tropics-summer-day.jpg");
    }

    function test_universal_time_is_greenwich() {
        compare(Adaptive.locate(tables, "Etc/UTC"), { latitude: 51.48, longitude: 0, continent: "europe", area: null });
        compare(Adaptive.locate(tables, "UTC").continent, "europe");
    }

    function test_antarctica_without_a_picture_of_its_own_is_south_america() {
        const some = ["europe-winter.jpg", "south-america-winter.jpg"];
        compare(pick(some, { continent: "antarctica", season: "winter", time: "day" }), "south-america-winter.jpg");
        const own = some.concat(["antarctica-winter.jpg"]);
        compare(pick(own, { continent: "antarctica", season: "winter", time: "day" }), "antarctica-winter.jpg");
    }

    function test_the_continent_and_the_season_of_four_seasons() {
        const four = [];
        for (const season of ["spring", "summer", "autumn", "winter"]) {
            for (const continent of ["africa", "asia", "australia", "europe", "north-america", "south-america"])
                four.push(season + "-" + continent + ".jpg");
        }
        compare(pick(four, { continent: "north-america", season: "autumn", time: "day" }), "autumn-north-america.jpg");
        compare(pick(four, { continent: "south-america", season: "winter", time: "night" }), "winter-south-america.jpg");
        compare(pick(four, { continent: "europe", season: "summer", time: "day" }), "summer-europe.jpg");
    }

    function test_a_missing_continent_gives_way_to_the_right_season() {
        const some = ["summer-asia.jpg", "summer-europe.jpg", "winter-europe.jpg"];
        compare(pick(some, { continent: "asia", season: "winter", time: "day" }), "winter-europe.jpg");
        // Without a continent, the season decides, then the name.
        compare(pick(some, { continent: null, season: "summer", time: "day" }), "summer-asia.jpg");
    }

    function test_the_sun_nearest_to_the_suns_height() {
        const states = [
            { id: "morning", when: { sun: 10 } },
            { id: "noon", when: { sun: 50 } },
            { id: "night", when: { time: "night" } },
        ];
        compare(Adaptive.pick(states, { sun: 45, time: "day", minutes: 720 }).id, "noon");
        compare(Adaptive.pick(states, { sun: 15, time: "day", minutes: 480 }).id, "morning");
        // By night, the night's, though its sun is nearer the morning's.
        compare(Adaptive.pick(states, { sun: -20, time: "night", minutes: 0 }).id, "night");
    }

    function test_by_the_clock_past_midnight_too() {
        const states = [
            { id: "breakfast", when: { clock: ["06:00", "09:00"] } },
            { id: "late", when: { clock: ["22:00", "02:00"] } },
            { id: "rest", when: {} },
        ];
        compare(Adaptive.pick(states, { minutes: 7 * 60 }).id, "breakfast");
        compare(Adaptive.pick(states, { minutes: 60 }).id, "late");
        compare(Adaptive.pick(states, { minutes: 23 * 60 }).id, "late");
        compare(Adaptive.pick(states, { minutes: 12 * 60 }).id, "rest");
    }

    function test_a_choice_shows_its_file_from_the_index() {
        const index = {
            pictures: { pebbles: { file: "pebbles.jpg" } },
            adaptive: { meadow: { states: [
                { id: "day", when: { time: "day" }, file: "meadow/day.jpg" },
                { id: "night", when: { time: "night" }, file: "meadow/night.jpg" },
            ] } },
        };
        const noon = new Date(Date.UTC(2026, 5, 21, 10, 0)), midnight = new Date(Date.UTC(2026, 5, 21, 22, 0));
        compare(Adaptive.resolve("meadow", index, warsaw, noon), "meadow/day.jpg");
        compare(Adaptive.resolve("meadow", index, warsaw, midnight), "meadow/night.jpg");
        // One state kept, whatever the time.
        compare(Adaptive.resolve("meadow/night", index, warsaw, noon), "meadow/night.jpg");
        compare(Adaptive.resolve("pebbles", index, warsaw, noon), "pebbles.jpg");
        compare(Adaptive.resolve("dusk", index, warsaw, noon), "");
        compare(Adaptive.resolve("meadow/dusk", index, warsaw, noon), "");
    }

    function test_ones_own_are_under_mine() {
        const index = Adaptive.merged(
            { pictures: { pebbles: { file: "pebbles.jpg" } }, adaptive: {} },
            { pictures: { beach: { file: "/var/lib/shapebit/wallpaper/mjs/pictures/beach.jpg" } },
              adaptive: { meadow: { states: [{ id: "day", when: {}, file: "/var/lib/shapebit/wallpaper/mjs/packages/meadow/day.png" }] } } });
        compare(Object.keys(index.pictures).sort(), ["mine/beach", "pebbles"]);
        verify(index.pictures["mine/beach"].mine);
        const now = new Date();
        compare(Adaptive.resolve("mine/beach", index, warsaw, now), "/var/lib/shapebit/wallpaper/mjs/pictures/beach.jpg");
        compare(Adaptive.resolve("mine/meadow", index, warsaw, now), "/var/lib/shapebit/wallpaper/mjs/packages/meadow/day.png");
        compare(Adaptive.resolve("mine/meadow/day", index, warsaw, now), "/var/lib/shapebit/wallpaper/mjs/packages/meadow/day.png");
        compare(Adaptive.merged({}, null), { pictures: {}, adaptive: {} });
    }

    function test_a_transition_for_each_change() {
        const wallpaper = { transitions: {
            default: { style: "dissolve", seconds: 30 },
            chosen: { style: "crossfade", seconds: 0.5 },
            between: [{ from: { time: "day" }, to: { time: "night" }, video: "meadow/sunset.webm" }],
        } };
        const day = { when: { season: "summer", time: "day" } }, night = { when: { season: "summer", time: "night" } };
        compare(Adaptive.transition(wallpaper, day, night, true), { style: "dissolve", seconds: 30, video: "meadow/sunset.webm" });
        // Not the other way round: the default.
        compare(Adaptive.transition(wallpaper, night, day, true), { style: "dissolve", seconds: 30, video: "" });
        // Chosen, at once, whatever the states.
        compare(Adaptive.transition(wallpaper, day, night, false), { style: "crossfade", seconds: 0.5, video: "" });
        // Without any, a minute's crossfade, and chosen, under half a second.
        compare(Adaptive.transition({}, day, night, true), { style: "crossfade", seconds: 60, video: "" });
        compare(Adaptive.transition(null, null, null, false), { style: "crossfade", seconds: 0.4, video: "" });
    }

    function test_the_day_from_sunrise_to_sunset() {
        // Warsaw at the June solstice: sunrise about 2:15 UTC, sunset about 19:00.
        fuzzyCompare(Adaptive.daylight(new Date(Date.UTC(2026, 5, 21, 10, 36)), warsaw), 0.5, 0.05);
        verify(Adaptive.daylight(new Date(Date.UTC(2026, 5, 21, 3, 0)), warsaw) < 0.1);
        compare(Adaptive.daylight(new Date(Date.UTC(2026, 5, 21, 22, 0)), warsaw), null);
        // Without a place, from 6 to 18 by the clock.
        compare(Adaptive.daylight(new Date(2026, 5, 21, 12, 0), null), 0.5);
        compare(Adaptive.daylight(new Date(2026, 5, 21, 20, 0), null), null);
    }

    function test_a_point_along_a_path() {
        const path = [[0, 1], [0.5, 0], [1, 1]];
        compare(Adaptive.along(path, 0), [0, 1]);
        compare(Adaptive.along(path, 0.5), [0.5, 0]);
        compare(Adaptive.along(path, 1), [1, 1]);
        compare(Adaptive.along(path, 0.25), [0.25, 0.5]);
    }

    function test_a_layer_fades_by_the_sun() {
        compare(Adaptive.fade([-2, -12], 10), 0);
        compare(Adaptive.fade([-2, -12], -7), 0.5);
        compare(Adaptive.fade([-2, -12], -20), 1);
        // Without the sun's height, stars by night, not by day.
        compare(Adaptive.fade([-2, -12], null, "night"), 1);
        compare(Adaptive.fade([-2, -12], null, "day"), 0);
        compare(Adaptive.fade([-6, 10], null, "day"), 1);
    }

    function test_a_layer_shows_when_each_condition_fits() {
        verify(Adaptive.fitsAll({ time: "day", season: "summer" }, { time: "day", season: "summer", minutes: 600 }));
        verify(!Adaptive.fitsAll({ time: "day" }, { time: "night", minutes: 0 }));
        verify(Adaptive.fitsAll({ clock: ["06:00", "09:00"] }, { minutes: 420 }));
        verify(Adaptive.fitsAll({}, {}));
    }
}
