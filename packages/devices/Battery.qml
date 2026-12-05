// The laptop's battery, through UPower: its charge, whether it charges, the
// time left, and whether it stops charging early, where it can (battery.js);
// and the power profile, through power-profiles-daemon. Computers without a
// battery have none.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.services
import "battery.js" as Logic

Singleton {
    id: battery

    readonly property UPowerDevice device: UPower.displayDevice
    readonly property bool available: (device?.ready ?? false) && device.isLaptopBattery && device.isPresent
    // From 0 to 100.
    readonly property int percent: Math.round((device?.percentage ?? 0) * 100)
    readonly property bool charging: device?.state === UPowerDeviceState.Charging
        || device?.state === UPowerDeviceState.PendingCharge
    readonly property bool full: device?.state === UPowerDeviceState.FullyCharged
    readonly property bool low: percent <= 10 && !charging && !full
    // As the tooltip says it, such as "2 h 15 min left".
    readonly property string timeText: full ? qsTr("Fully charged")
        : charging ? ((device?.timeToFull ?? 0) > 0 ? qsTr("%1 until full").arg(duration(device.timeToFull)) : qsTr("Charging"))
        : (device?.timeToEmpty ?? 0) > 0 ? qsTr("%1 left").arg(duration(device.timeToEmpty)) : ""

    // The bolt drawn inside the icon while charging, on a grid 6 wide and 10
    // high.
    readonly property string bolt: "M3.8.4.6 5.6H3l-.8 4 3.2-5.2H3z"

    // The profiles that this computer offers, in order.
    readonly property var profiles: [
        { profile: PowerProfile.PowerSaver, name: qsTr("Power Saver"), detail: qsTr("Longer battery life") },
        { profile: PowerProfile.Balanced, name: qsTr("Balanced"), detail: qsTr("Speed and battery life") },
        ...PowerProfiles.hasPerformanceProfile
            ? [{ profile: PowerProfile.Performance, name: qsTr("Performance"), detail: qsTr("Fastest, uses more power") }] : [],
    ]
    readonly property int profile: PowerProfiles.profile

    function setProfile(profile: int) {
        PowerProfiles.profile = profile;
    }

    function duration(seconds: real): string {
        const minutes = Math.round(seconds / 60);
        const hours = Math.floor(minutes / 60);
        return hours ? qsTr("%1 h %2 min").arg(hours).arg(minutes % 60) : qsTr("%1 min").arg(minutes);
    }

    // The batteries that can stop charging early, at UPower's threshold,
    // about 80%, to last longer; read again as Settings opens.
    property var limits: []
    readonly property bool limitable: limits.length > 0
    readonly property bool limited: limits.some(l => l.enabled)
    function setLimited(on: bool) {
        limiter.command = ["sh", "-c", 'for p; do busctl call org.freedesktop.UPower "$p" org.freedesktop.UPower.Device '
            + 'EnableChargeThreshold b "$0" || exit; done', String(on), ...limits.map(l => l.path)];
        limiter.running = true;
    }

    Connections {
        id: opening
        target: Settings

        // As Settings opens, and as this is made with it open, such as after
        // a reload.
        Component.onCompleted: opening.onOpenOnChanged()

        function onOpenOnChanged() {
            if (Settings.openOn)
                reader.running = true;
        }
    }
    Process {
        id: reader

        command: ["sh", "-c", 'for p in $(busctl call org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower '
            + 'EnumerateDevices | grep -o \'"/[^"]*"\' | tr -d \'"\'); do echo "$p" $(busctl get-property org.freedesktop.UPower "$p" '
            + 'org.freedesktop.UPower.Device Type ChargeThresholdSupported ChargeThresholdEnabled 2>/dev/null); done']
        running: true
        stdout: StdioCollector {
            onStreamFinished: battery.limits = Logic.limits(text)
        }
    }
    Process {
        id: limiter

        onRunningChanged: {
            if (!running)
                reader.running = true;
        }
    }
}
