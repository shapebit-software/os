// What the computer is (about.js), run by qmltestrunner.
import QtQuick
import QtTest
import "about.js" as About

TestCase {
    name: "About"

    function test_the_output_is_read_by_sections() {
        compare(About.sections("--- cpu\n{}\n--- memory\nMemTotal: 1 kB\n"), { cpu: "{}", memory: "MemTotal: 1 kB" });
    }

    function test_the_model_is_as_its_maker_sells_it() {
        compare(About.model("LENOVO\n21CB0057PB\nThinkPad X1 Carbon Gen 10"), "Lenovo ThinkPad X1 Carbon Gen 10");
        compare(About.model("Dell Inc.\nXPS 13 9310\n"), "Dell XPS 13 9310");
        compare(About.model("Hewlett-Packard\nHP 250 15.6 inch G10 Notebook PC\n"), "HP 250 15.6 inch G10 Notebook PC");
        compare(About.model("To Be Filled By O.E.M.\nTo Be Filled By O.E.M.\n"), "Unknown");
        compare(About.model("QEMU\nStandard PC (Q35 + ICH9, 2009)\npc-q35-9.2"), "QEMU Standard PC (Q35 + ICH9, 2009)");
    }

    function test_the_processor_has_its_name_and_threads() {
        const lscpu = JSON.stringify({ lscpu: [{ field: "Model name:", data: "12th Gen Intel(R) Core(TM) i3-1215U" },
                                               { field: "CPU(s):", data: "8" }] });
        compare(About.processor(lscpu), "12th Gen Intel Core i3-1215U × 8");
        compare(About.processor(""), "Unknown");
    }

    function test_memory_is_in_gigabytes_as_sold() {
        compare(About.memory("MemTotal:       16012345 kB\n"), "16 GB");
    }

    function test_graphics_are_named_by_maker_and_marketing_name() {
        const text = '00:02.0 "VGA compatible controller" "Intel Corporation" "Alder Lake-UP3 GT2 [Iris Xe Graphics]" -r0c "Lenovo" "x"\n'
            + '01:00.0 "VGA compatible controller" "Advanced Micro Devices, Inc. [AMD/ATI]" "Navi 33 [Radeon RX 7600]" -rc7 "" ""';
        compare(About.graphics(text), "Intel Iris Xe Graphics, AMD Radeon RX 7600");
        compare(About.graphics(""), "Unknown");
    }

    function test_security_is_read_from_its_programs() {
        compare(About.secureBoot("SecureBoot enabled\n"), "On");
        compare(About.secureBoot("SecureBoot disabled\n"), "Off");
        compare(About.secureBoot("EFI variables are not supported on this system\n"), "");
        verify(About.sealed("BOOT_IMAGE=x composefs=abc123 rw"));
        verify(!About.sealed("BOOT_IMAGE=x rw"));
        verify(About.homeEncrypted('{"storage":"luks"}'));
        verify(!About.homeEncrypted("not json"));
    }

    function test_the_device_name_is_its_pretty_name_first() {
        compare(About.deviceName('{"Hostname":"fedora","StaticHostname":"laptop","PrettyHostname":"Ann\'s laptop"}'), "Ann's laptop");
        compare(About.deviceName('{"Hostname":"fedora","StaticHostname":null,"PrettyHostname":null}'), "fedora");
    }

    function test_sizes_read_as_people_read_them() {
        compare(About.size(12400000000), "12.4 GB");
        compare(About.size(530000000), "530 MB");
        compare(About.size(0), "Nothing");
    }

    function test_running_low_is_told_as_it_gets_worse() {
        verify(About.warns("low", "ok"));
        verify(About.warns("full", "low"));
        verify(!About.warns("low", "low"));
        verify(!About.warns("low", "critical"));
        verify(!About.warns("ok", "ok"));
    }

    function test_running_low_again_is_told_again() {
        compare(About.told("critical", "low"), "critical");
        compare(About.told("low", "critical"), "critical");
        compare(About.told("ok", "critical"), "ok");
    }
}
