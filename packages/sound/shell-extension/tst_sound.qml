// The sound devices' profiles (sound.js), run by qmltestrunner.
import QtQuick
import QtTest
import "sound.js" as Sound

TestCase {
    name: "Sound"

    function device(id, profiles, current) {
        return { id: id, type: "PipeWire:Interface:Device",
                 info: { props: { "media.class": "Audio/Device", "device.description": `Card ${id}` },
                         params: { EnumProfile: profiles, Profile: [{ index: current }] } } };
    }

    function test_devices_with_more_than_one_profile_there_are_listed() {
        const dump = [
            device(40, [{ index: 0, name: "off" }, { index: 1, name: "output:hdmi", description: "HDMI" },
                        { index: 2, name: "output:analog", description: "Analog", available: "yes" },
                        { index: 3, name: "output:spdif", description: "S/PDIF", available: "no" }], 2),
            device(41, [{ index: 0, name: "off" }, { index: 1, name: "a2dp", description: "High fidelity" }], 1),
            { id: 42, type: "PipeWire:Interface:Node", info: { props: { "media.class": "Audio/Sink" } } },
        ];
        const listed = Sound.profiles(dump);
        compare(listed.length, 1);
        compare(listed[0].name, "Card 40");
        compare(listed[0].profiles.map(p => p.name), ["HDMI", "Analog"]);
        compare(listed[0].current, 2);
    }

    function test_a_stream_is_named_by_its_application() {
        compare(Sound.streamName({ "application.name": "Firefox", "media.name": "Video" }, ""), "Firefox");
        compare(Sound.streamName({ "media.name": "Video" }, ""), "Video");
    }
}
