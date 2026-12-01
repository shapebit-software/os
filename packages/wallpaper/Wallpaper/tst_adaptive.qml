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
        compare(Adaptive.conditions(new Date(Date.UTC(2026, 11, 21, 11, 0)), warsaw), { continent: "europe", area: "none", season: "winter", time: "day" });
        // Dark before five in Warsaw's December.
        compare(Adaptive.conditions(new Date(Date.UTC(2026, 11, 21, 16, 0)), warsaw).time, "night");
        // The same moment is a summer morning in Sydney.
        compare(Adaptive.conditions(new Date(Date.UTC(2026, 11, 21, 20, 0)), sydney), { continent: "australia", area: "none", season: "summer", time: "day" });
    }

    function test_without_a_place_the_clock_decides() {
        compare(Adaptive.conditions(new Date(2026, 6, 1, 12, 0), null), { continent: null, area: null, season: "summer", time: "day" });
        compare(Adaptive.conditions(new Date(2026, 6, 1, 23, 0), null).time, "night");
    }

    function test_the_picture_that_matches_most() {
        const all = ["spring-day.jpg", "spring-night.jpg", "winter-day.jpg", "winter-night.jpg"];
        compare(Adaptive.pick(all, { season: "winter", time: "night" }), "winter-night.jpg");
        compare(Adaptive.pick(all, { season: "spring", time: "day" }), "spring-day.jpg");
    }

    function test_a_missing_picture_gives_way_to_the_right_season() {
        // No summer night: a summer day, not a winter night.
        const some = ["summer-day.jpg", "winter-day.jpg", "winter-night.jpg"];
        compare(Adaptive.pick(some, { season: "summer", time: "night" }), "summer-day.jpg");
        // A winter's night with only a winter's day: that, not autumn.
        const four = ["europe-autumn.jpg", "europe-spring.jpg", "europe-summer.jpg", "europe-winter-day.jpg"];
        compare(Adaptive.pick(four, { continent: "europe", season: "winter", time: "night" }), "europe-winter-day.jpg");
    }

    function test_a_wallpaper_uses_only_its_words() {
        compare(Adaptive.pick(["day.jpg", "night.jpg"], { season: "autumn", time: "night" }), "night.jpg");
        compare(Adaptive.pick(["autumn.jpg", "spring.jpg"], { season: "autumn", time: "night" }), "autumn.jpg");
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
        compare(Adaptive.pick(pictures, { continent: "europe", area: "north", season: "winter", time: "day" }), "north-winter.jpg");
        // Germany, in no area: Europe's.
        compare(Adaptive.pick(pictures, { continent: "europe", area: "none", season: "winter", time: "day" }), "europe-winter.jpg");
        // Canada, without a picture of the north: North America's.
        compare(Adaptive.pick(["europe-winter.jpg", "north-america-winter.jpg"], { continent: "north-america", area: "north", season: "winter", time: "day" }),
                "north-america-winter.jpg");
        // But the season first: the north in summer, Europe's summer.
        compare(Adaptive.pick(["europe-summer.jpg", "north-winter.jpg"], { continent: "europe", area: "north", season: "summer", time: "day" }),
                "europe-summer.jpg");
    }

    function test_without_night_pictures_a_day_one_is_as_good_by_night() {
        // Norway on a summer's night: the north's day, not Europe's.
        const pictures = ["europe-summer.jpg", "north-summer-day.jpg"];
        compare(Adaptive.pick(pictures, { continent: "europe", area: "north", season: "summer", time: "night" }), "north-summer-day.jpg");
        // With a night picture of the north, that.
        const night = pictures.concat(["north-summer-night.jpg"]);
        compare(Adaptive.pick(night, { continent: "europe", area: "north", season: "summer", time: "night" }), "north-summer-night.jpg");
    }

    function test_an_area_picture_by_day_does_not_show_outside_its_area() {
        // Buenos Aires at noon, in no area: South America's, though it has no
        // "day" and the desert's has.
        const pictures = ["desert-summer-day.jpg", "south-america-summer.jpg", "tropics-summer-day.jpg"];
        compare(Adaptive.pick(pictures, { continent: "south-america", area: "none", season: "summer", time: "day" }), "south-america-summer.jpg");
        // São Paulo, in the tropics: the tropics'.
        compare(Adaptive.pick(pictures, { continent: "south-america", area: "tropics", season: "summer", time: "day" }), "tropics-summer-day.jpg");
    }

    function test_universal_time_is_greenwich() {
        compare(Adaptive.locate(tables, "Etc/UTC"), { latitude: 51.48, longitude: 0, continent: "europe", area: null });
        compare(Adaptive.locate(tables, "UTC").continent, "europe");
    }

    function test_antarctica_without_a_picture_of_its_own_is_south_america() {
        const some = ["europe-winter.jpg", "south-america-winter.jpg"];
        compare(Adaptive.pick(some, { continent: "antarctica", season: "winter", time: "day" }), "south-america-winter.jpg");
        const own = some.concat(["antarctica-winter.jpg"]);
        compare(Adaptive.pick(own, { continent: "antarctica", season: "winter", time: "day" }), "antarctica-winter.jpg");
    }

    function test_the_continent_and_the_season_of_four_seasons() {
        const four = [];
        for (const season of ["spring", "summer", "autumn", "winter"]) {
            for (const continent of ["africa", "asia", "australia", "europe", "north-america", "south-america"])
                four.push(season + "-" + continent + ".jpg");
        }
        compare(Adaptive.pick(four, { continent: "north-america", season: "autumn", time: "day" }), "autumn-north-america.jpg");
        compare(Adaptive.pick(four, { continent: "south-america", season: "winter", time: "night" }), "winter-south-america.jpg");
        compare(Adaptive.pick(four, { continent: "europe", season: "summer", time: "day" }), "summer-europe.jpg");
    }

    function test_a_missing_continent_gives_way_to_the_right_season() {
        const some = ["summer-asia.jpg", "summer-europe.jpg", "winter-europe.jpg"];
        compare(Adaptive.pick(some, { continent: "asia", season: "winter", time: "day" }), "winter-europe.jpg");
        // Without a continent, the season decides, then the name.
        compare(Adaptive.pick(some, { continent: null, season: "summer", time: "day" }), "summer-asia.jpg");
    }

    function test_an_adaptive_wallpaper_is_a_folder_of_the_index() {
        const index = { "pebbles.jpg": {}, "meadow/day.jpg": {}, "meadow/night.jpg": {} };
        compare(Adaptive.sets(index), { meadow: ["day.jpg", "night.jpg"] });
        compare(Adaptive.resolve("meadow", index, warsaw, new Date(Date.UTC(2026, 5, 21, 10, 0))), "meadow/day.jpg");
        compare(Adaptive.resolve("pebbles.jpg", index, warsaw, new Date()), "pebbles.jpg");
    }
}
