// The formats as the environment (locales.js), run by qmltestrunner.
import QtQuick
import QtTest
import "locales.js" as Locales

TestCase {
    name: "Locales"

    function test_formats_set_dates_numbers_money_measures_and_paper() {
        const text = Locales.environment("pl_PL.UTF-8");
        for (const category of ["LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER"])
            verify(text.includes(`${category}=pl_PL.UTF-8\n`), category);
        verify(!text.includes("LANG="));
        verify(!text.includes("LC_MESSAGES"));
    }

    function test_no_formats_leave_the_systems_language() {
        compare(Locales.environment("").split("\n").filter(l => l && !l.startsWith("#")), []);
    }

    function test_the_language_sets_the_locale_messages_and_gettexts_order() {
        const lines = Locales.languageEnvironment("bg_BG.UTF-8").split("\n").filter(l => l && !l.startsWith("#"));
        compare(lines, ["LANG=bg_BG.UTF-8", "LC_MESSAGES=bg_BG.UTF-8", "LANGUAGE=bg_BG:bg:en"]);
        verify(Locales.languageEnvironment("en_GB.UTF-8").includes("LANGUAGE=en_GB:en\n"));
    }

    function test_no_language_leaves_the_systems() {
        compare(Locales.languageEnvironment("").split("\n").filter(l => l && !l.startsWith("#")), []);
    }

    function test_the_catalog_of_a_locale_is_the_most_exact_there_is_or_english() {
        compare(Locales.catalog("pt_BR.UTF-8", ["en", "pt", "pt_BR"]), "pt_BR");
        compare(Locales.catalog("pt_PT.UTF-8", ["en", "pt", "pt_BR"]), "pt");
        compare(Locales.catalog("bg_BG.UTF-8@latin", ["en", "bg"]), "bg");
        compare(Locales.catalog("de_DE.UTF-8", ["en", "bg"]), "en");
        compare(Locales.catalog("C.UTF-8", ["en", "bg"]), "en");
    }

    function test_only_locales_of_translated_languages_and_english_are_offered() {
        compare(Locales.translated(["bg_BG.UTF-8", "de_DE.UTF-8", "en_GB.UTF-8", "en_US.UTF-8", "pl_PL.UTF-8"], ["en", "pl"]),
                ["en_GB.UTF-8", "en_US.UTF-8", "pl_PL.UTF-8"]);
    }

    function test_the_installed_utf8_locales_are_named_as_localectl_names_them() {
        compare(Locales.installedLocales("C\nC.utf8\nPOSIX\nar_EG\nar_EG.utf8\npl_PL.iso88592\npl_PL.utf8\n"
            + "sr_RS.utf8@latin\nzh_CN.gb18030\nzh_CN.utf8\nast_ES.utf8\n"), ["ar_EG.UTF-8", "pl_PL.UTF-8", "zh_CN.UTF-8", "ast_ES.UTF-8"]);
    }

    function test_each_language_is_one_choice() {
        const installed = ["bg_BG.UTF-8", "de_DE.UTF-8", "en_AU.UTF-8", "en_GB.UTF-8", "en_US.UTF-8", "pl_PL.UTF-8", "es_MX.UTF-8"];
        compare(Locales.languageChoices(installed, ["en", "pl", "es", "ar"], ""), ["en_US.UTF-8", "pl_PL.UTF-8", "es_MX.UTF-8"]);
        // The system's own locale, where it is of the language.
        compare(Locales.languageChoices(installed, ["en", "pl"], "en_GB.UTF-8"), ["en_GB.UTF-8", "pl_PL.UTF-8"]);
    }

    function test_a_locale_shows_as_its_languages_choice() {
        const offered = ["en_US.UTF-8", "pl_PL.UTF-8"];
        compare(Locales.choiceOf("en_GB.UTF-8", offered, ["en", "pl"]), "en_US.UTF-8");
        compare(Locales.choiceOf("pl_PL.UTF-8", offered, ["en", "pl"]), "pl_PL.UTF-8");
        compare(Locales.choiceOf("de_DE.UTF-8", offered, ["en", "pl"]), "en_US.UTF-8");
    }

    function test_qt_names_have_no_encoding() {
        compare(Locales.qtName("de_DE.UTF-8"), "de_DE");
    }

    // A regression: settings that load with no language first, then the
    // person's, reloaded the shell, which loaded them so again, without end.
    function test_the_shell_reloads_for_a_change_of_language_only_after_the_first() {
        const languages = ["en", "ar", "pl"];
        compare(Locales.nextCatalog("", "", languages), { catalog: "", reloads: false });
        compare(Locales.nextCatalog("", "ar_EG.UTF-8", languages), { catalog: "ar", reloads: false });
        compare(Locales.nextCatalog("ar", "ar_SA.UTF-8", languages), { catalog: "ar", reloads: false });
        compare(Locales.nextCatalog("ar", "pl_PL.UTF-8", languages), { catalog: "pl", reloads: true });
        // Back to the system's, not known yet.
        compare(Locales.nextCatalog("pl", "", languages), { catalog: Locales.unknown, reloads: true });
        compare(Locales.nextCatalog(Locales.unknown, "", languages), { catalog: Locales.unknown, reloads: false });
    }

    function test_words_switch_in_place_and_only_a_new_direction_reloads() {
        const languages = ["en", "ar", "pl", "zh_CN"];
        compare(Locales.nextCatalog("en", "pl_PL.UTF-8", languages), { catalog: "pl", reloads: false });
        compare(Locales.nextCatalog("pl", "zh_CN.UTF-8", languages), { catalog: "zh_CN", reloads: false });
        compare(Locales.nextCatalog("zh_CN", "ar_EG.UTF-8", languages), { catalog: "ar", reloads: true });
        compare(Locales.nextCatalog(Locales.unknown, "pl_PL.UTF-8", languages), { catalog: "pl", reloads: true });
    }
}
