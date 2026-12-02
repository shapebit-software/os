// What the clock adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/clock.qml, with its
// QML as the module qs.clock beside it: the clock on the bars, with its
// options in Settings > Bars, and the time's rows in Settings > Language &
// Region, the language's section.
import QtQuick
import qs.clock
import qs.services

Extension {
    name: "clock"
    api: 2
    items: ({
        clock: { label: "Clock", kind: "widget", sample: "09:41", component: clock,
            place: { bar: "system", align: "start", order: 10 },
            options: [
                { label: "Weekday", detail: "Before the date", kind: "toggle",
                  on: Time.weekday, toggle: () => Time.weekday = !Time.weekday },
                { label: "Date", detail: "Before the time", kind: "toggle",
                  on: Time.date, toggle: () => Time.date = !Time.date },
                { label: "Seconds", detail: "In the time", kind: "toggle",
                  on: Time.seconds, toggle: () => Time.seconds = !Time.seconds },
            ] },
    })
    rows: ({ language: [
        { label: "Region format", detail: "Dates in the bar and on the lock screen", kind: "choice",
          options: ["US", "UK", "EU"], selected: Time.regionShown, select: o => Time.region = o },
        { label: "Time zone", detail: "For the whole computer; needs an administrator", kind: "select",
          options: Time.zones.map(z => [z.replace(/_/g, " "), z]), selected: Time.zone,
          select: z => Time.set(["set-timezone", z]) },
        { label: "Set time automatically", detail: "From the network", kind: "toggle", on: Time.automatic,
          toggle: () => Time.set(["set-ntp", String(!Time.automatic)]) },
        { label: "Time format", detail: "Shown in the top bar and lock screen", kind: "choice",
          options: ["12-hour", "24-hour"], selected: Time.timeFormat, select: o => Time.timeFormat = o },
    ] })

    property Component clock: Component { ClockItem {} }
}
