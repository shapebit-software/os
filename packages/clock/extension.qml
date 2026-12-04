// What the clock adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/clock.qml, with its
// QML as the module qs.clock beside it: the clock on the bars, with its
// options in Settings > Bars, and the time's rows in Settings > Language &
// Region, the language's section.
pragma Translator: "clock"
import QtQuick
import qs.clock
import qs.services

Extension {
    name: "clock"
    api: 2
    items: ({
        clock: { label: qsTr("Clock"), kind: "widget", sample: "09:41", component: clock,
            place: { bar: "system", align: "start", order: 10 },
            options: [
                { label: qsTr("Weekday"), detail: qsTr("Before the date"), kind: "toggle",
                  on: Time.weekday, toggle: () => Time.weekday = !Time.weekday },
                { label: qsTr("Date"), detail: qsTr("Before the time"), kind: "toggle",
                  on: Time.date, toggle: () => Time.date = !Time.date },
                { label: qsTr("Seconds"), detail: qsTr("In the time"), kind: "toggle",
                  on: Time.seconds, toggle: () => Time.seconds = !Time.seconds },
            ] },
    })
    rows: ({ language: [
        { label: qsTr("Time zone"), detail: qsTr("For the whole computer; needs an administrator"), kind: "select",
          options: Time.zones.map(z => [z.replace(/_/g, " "), z]), selected: Time.zone,
          select: z => Time.set(["set-timezone", z]) },
        { label: qsTr("Set time automatically"), detail: qsTr("From the network"), kind: "toggle", on: Time.automatic,
          toggle: () => Time.set(["set-ntp", String(!Time.automatic)]) },
        { label: qsTr("Time format"), detail: qsTr("Shown in the top bar and lock screen"), kind: "choice",
          options: [[qsTr("12-hour"), "12-hour"], [qsTr("24-hour"), "24-hour"]], selected: Time.timeFormat, select: o => Time.timeFormat = o },
    ] })

    property Component clock: Component { ClockItem {} }
}
