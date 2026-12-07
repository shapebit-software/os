// hypridle's configuration (idle.js), run by qmltestrunner.
import QtQuick
import QtTest
import "idle.js" as Idle

TestCase {
    name: "Idle"

    function test_each_idle_time_is_a_listener_and_never_is_none() {
        const all = Idle.config({ lockCommand: "lock", lockAfter: 300, screenOffAfter: 600, suspendAfter: 900 });
        verify(all.includes("timeout = 300\n    on-timeout = lock"));
        verify(all.includes("timeout = 600\n    on-timeout = hyprctl dispatch 'hl.dsp.dpms(\"off\")'"));
        verify(all.includes("timeout = 900\n    on-timeout = systemctl suspend"));
        const none = Idle.config({ lockCommand: "lock", lockAfter: 0, screenOffAfter: 0, suspendAfter: 0 });
        verify(!none.includes("listener"));
    }

    function test_sleep_locks_first_and_waits_for_it() {
        const all = Idle.config({ lockCommand: "lock", lockAfter: 0, screenOffAfter: 0, suspendAfter: 0 });
        verify(all.includes("before_sleep_cmd = lock"));
        verify(all.includes("inhibit_sleep = 3"));
    }
}
