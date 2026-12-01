// What the clock adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/clock.qml, with its
// QML as the module qs.clock beside it: the clock on the bars and Settings >
// Time.
import QtQuick
import qs.clock
import qs.services

Extension {
    name: "clock"
    api: 2
    items: ({
        clock: { label: "Clock", kind: "widget", sample: "09:41", component: clock,
            place: { bar: "system", align: "start", order: 10 } },
    })
    sections: [
        { id: "time", name: "Time", group: "personal", icon: "M2 8a6 6 0 1 0 12 0a6 6 0 1 0-12 0zM8 4.5V8l2.4 1.6", rows: [
            { label: "Time zone", detail: "For the whole computer; needs an administrator", kind: "select",
              options: Time.zones.map(z => [z.replace(/_/g, " "), z]), selected: Time.zone,
              select: z => Time.set(["set-timezone", z]) },
            { label: "Set time automatically", detail: "From the network", kind: "toggle", on: Time.automatic,
              toggle: () => Time.set(["set-ntp", String(!Time.automatic)]) },
            { label: "Time format", detail: "Shown in the top bar and lock screen", kind: "choice",
              options: ["12-hour", "24-hour"], selected: Time.timeFormat, select: o => Time.timeFormat = o },
            { label: "Region format", detail: "Dates in the bar and on the lock screen", kind: "choice",
              options: ["US", "UK", "EU"], selected: Time.regionShown, select: o => Time.region = o },
        ] },
    ]

    property Component clock: Component { ClockItem {} }
}
