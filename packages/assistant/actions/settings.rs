// Actions that change settings, which can be undone, and those that turn the
// computer off, which ask every time; and how the settings are now.

use serde_json::{Map, Value};

use super::{Context, Done, Failed, Plan, flag, number, on_off, run, text};
use crate::system::fill;
use crate::translations::tr;

/// The speakers' level, 0 to 100, and whether they are muted.
pub(super) fn volume() -> Result<(i64, bool), Failed> {
    let said = run(&["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"], 20)?;
    let words: Vec<&str> = said.split_whitespace().collect();
    let level: f64 = words.get(1).and_then(|w| w.parse().ok()).ok_or("unknown")?;
    Ok(((level * 100.0).round() as i64, words.contains(&"[MUTED]")))
}

pub(super) fn brightness() -> Result<i64, Failed> {
    // device,class,current,percent,max
    let said = run(&["brightnessctl", "--class=backlight", "--machine-readable"], 20)?;
    said.split(',')
        .nth(3)
        .and_then(|p| p.trim_end_matches('%').parse().ok())
        .ok_or_else(|| "unknown".into())
}

pub(super) fn wifi_on() -> Result<bool, Failed> {
    Ok(run(&["nmcli", "radio", "wifi"], 20)?.trim() == "enabled")
}

pub(super) fn bluetooth_on() -> Result<bool, Failed> {
    Ok(run(&["bluetoothctl", "show"], 20)?
        .lines()
        .any(|line| line.trim() == "Powered: yes"))
}

// Changing settings, which can be undone.

pub(super) fn set_brightness(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let percent = number(arguments, "percent");
    let title = fill(
        &tr("Set brightness to {percent}%"),
        &[("percent", &percent.to_string())],
    );
    Ok(Plan::new(title, move || {
        let before = brightness()?;
        run(
            &["brightnessctl", "--class=backlight", "set", &format!("{percent}%")],
            20,
        )?;
        Ok(Done::undone(format!("Brightness is {percent}%."), move || {
            run(
                &["brightnessctl", "--class=backlight", "set", &format!("{before}%")],
                20,
            )
            .map(drop)
        }))
    }))
}

pub(super) fn set_volume(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let percent = number(arguments, "percent");
    let title = fill(&tr("Set volume to {percent}%"), &[("percent", &percent.to_string())]);
    Ok(Plan::new(title, move || {
        let (before, _) = volume()?;
        run(
            &["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", &format!("{percent}%")],
            20,
        )?;
        Ok(Done::undone(format!("Volume is {percent}%."), move || {
            run(
                &["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", &format!("{before}%")],
                20,
            )
            .map(drop)
        }))
    }))
}

pub(super) fn set_mute(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let muted = flag(arguments, "muted");
    let speaker = text(arguments, "device") == "speaker";
    let node = if speaker {
        "@DEFAULT_AUDIO_SINK@"
    } else {
        "@DEFAULT_AUDIO_SOURCE@"
    };
    let name = if speaker { "the speakers" } else { "the microphone" };
    let title = fill(
        &if muted { tr("Mute {name}") } else { tr("Unmute {name}") },
        &[("name", name)],
    );
    Ok(Plan::new(title, move || {
        let before = run(&["wpctl", "get-volume", node], 20)?.contains("[MUTED]");
        run(&["wpctl", "set-mute", node, if muted { "1" } else { "0" }], 20)?;
        let named = format!("{}{}", name[..1].to_uppercase(), &name[1..]);
        Ok(Done::undone(
            format!("{named} {}.", if muted { "muted" } else { "on" }),
            move || run(&["wpctl", "set-mute", node, if before { "1" } else { "0" }], 20).map(drop),
        ))
    }))
}

pub(super) fn set_do_not_disturb(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let enabled = flag(arguments, "enabled");
    let context = context.clone();
    let title = if enabled {
        tr("Turn Do Not Disturb on")
    } else {
        tr("Turn Do Not Disturb off")
    };
    Ok(Plan::new(title, move || {
        let before = context.shell("doNotDisturb", &[])? == "true";
        context.shell("setDoNotDisturb", &[if enabled { "true" } else { "false" }])?;
        Ok(Done::undone(
            format!("Do Not Disturb is {}.", on_off(enabled)),
            move || {
                context
                    .shell("setDoNotDisturb", &[if before { "true" } else { "false" }])
                    .map(drop)
            },
        ))
    }))
}

pub(super) fn set_keyboard_layout(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let code = text(arguments, "layout").trim().to_lowercase();
    let context = context.clone();
    let title = fill(&tr("Switch the keyboard to {code}"), &[("code", &code)]);
    Ok(Plan::new(title, move || {
        let before = context.shell("keyboardLayout", &[])?;
        if context.shell("setKeyboardLayout", &[&code])? != "true" {
            return Err(fill(
                &tr("The {code} layout isn't among the keyboards in Settings > Keyboard."),
                &[("code", &code)],
            ));
        }
        Ok(Done::undone(format!("The keyboard layout is {code}."), move || {
            context.shell("setKeyboardLayout", &[&before]).map(drop)
        }))
    }))
}

pub(super) fn set_wifi(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let enabled = flag(arguments, "enabled");
    let title = if enabled {
        tr("Turn Wi-Fi on")
    } else {
        tr("Turn Wi-Fi off")
    };
    Ok(Plan::new(title, move || {
        let before = wifi_on()?;
        run(&["nmcli", "radio", "wifi", on_off(enabled)], 20)?;
        Ok(Done::undone(format!("Wi-Fi is {}.", on_off(enabled)), move || {
            run(&["nmcli", "radio", "wifi", on_off(before)], 20).map(drop)
        }))
    }))
}

pub(super) fn set_bluetooth(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let enabled = flag(arguments, "enabled");
    let title = if enabled {
        tr("Turn Bluetooth on")
    } else {
        tr("Turn Bluetooth off")
    };
    Ok(Plan::new(title, move || {
        let before = bluetooth_on()?;
        run(&["bluetoothctl", "power", on_off(enabled)], 20)?;
        Ok(Done::undone(format!("Bluetooth is {}.", on_off(enabled)), move || {
            run(&["bluetoothctl", "power", on_off(before)], 20).map(drop)
        }))
    }))
}

// What asks every time.

pub(super) fn power_off(_: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    Ok(Plan::new(tr("Shut down"), || {
        run(&["systemctl", "poweroff"], 20).map(|_| Done::said("Shutting down."))
    })
    .detail(tr("Apps that are open close, and unsaved work is lost.")))
}

pub(super) fn restart(_: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    Ok(Plan::new(tr("Restart"), || {
        run(&["systemctl", "reboot"], 20).map(|_| Done::said("Restarting."))
    })
    .detail(tr("Apps that are open close, and unsaved work is lost.")))
}
