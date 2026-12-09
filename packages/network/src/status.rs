//! What the shell shows of NetworkManager, as it changes: whether the network
//! in use asks to sign in on a web page first, as in a hotel (its
//! connectivity is "portal"), and the saved Wi-Fi networks, each metered or
//! not; and marking one metered, on which updates wait (packages/updates,
//! apps/flatpak).
//!
//! To the shell: {"portal": bool}, and {"saved": {ssid: {"uuid", "metered"}}},
//! at first, again whenever NetworkManager starts, and as they change.

use std::collections::HashMap;

use futures_lite::StreamExt;
use serde_json::{Map, Value, json};
use zbus::message::Type;
use zbus::{MatchRule, MessageStream, OwnedObjectPath, OwnedVariant, Variant, proxy};

use crate::bus::{CALL_TIME, Failed, PROPERTY_TIME, proxy, system, timed};
use crate::shell::tell;
use crate::wifi::{ConnectionProxy, MANAGER_PATH, NetworkManagerProxy, SERVICE, Settings};

const SETTINGS_PATH: &str = "/org/freedesktop/NetworkManager/Settings";
// The interfaces of the settings and of each saved connection start so.
const SETTINGS_INTERFACE: &str = "org.freedesktop.NetworkManager.Settings";
// NetworkManager's connectivity that asks to sign in first, and the metered
// values a person sets: yes and no (the others are its guesses).
const PORTAL: u32 = 2;
const METERED: i32 = 1;
const NOT_METERED: i32 = 2;

#[proxy(
    interface = "org.freedesktop.NetworkManager.Settings",
    default_service = "org.freedesktop.NetworkManager"
)]
trait SavedConnections {
    fn list_connections(&self) -> zbus::Result<Vec<OwnedObjectPath>>;
    fn get_connection_by_uuid(&self, uuid: &str) -> zbus::Result<OwnedObjectPath>;
}

/// Tells the shell the connectivity and the saved networks: when
/// NetworkManager starts (bus::watch), and now if it runs.
pub async fn tell_all() {
    tell_portal().await;
    tell_saved().await;
}

/// Tells the shell each change: of the connectivity, a property of
/// NetworkManager's own object; of the saved networks, a signal of its
/// settings' own interfaces (NewConnection, ConnectionRemoved, Updated,
/// Removed), not others that their objects may send. The bus routes by
/// NetworkManager's name, so the streams outlast a restart of it.
pub async fn watch() {
    let rule = |build: zbus::match_rule::Builder<'static>| build.msg_type(Type::Signal).sender(SERVICE).build();
    let connectivity = rule(
        MatchRule::builder()
            .path(MANAGER_PATH)
            .interface("org.freedesktop.DBus.Properties")
            .member("PropertiesChanged"),
    );
    let settings = rule(MatchRule::builder().path_namespace(SETTINGS_PATH));
    let (Ok(connectivity), Ok(settings)) = (connectivity, settings) else {
        return;
    };
    let streams = (
        MessageStream::for_match_rule(connectivity, system(), None).await,
        MessageStream::for_match_rule(settings, system(), None).await,
    );
    let (Ok(connectivity), Ok(settings)) = streams else {
        return;
    };
    crate::bus::spawn(async move {
        let mut changes = connectivity;
        while let Some(Ok(message)) = changes.next().await {
            let body = message.body();
            let changed: Option<(String, HashMap<String, OwnedVariant>, Vec<String>)> = body.deserialize().ok();
            if let Some((_, values, _)) = changed
                && let Some(state) = values.get("Connectivity").and_then(|v| u32::try_from(&**v).ok())
            {
                tell(&json!({ "portal": state == PORTAL }));
            }
        }
    });
    // A burst of signals, as when a connection is saved, reads them once
    // more after the one under way, not once for each.
    let (wake, woken) = async_channel::bounded::<()>(1);
    crate::bus::spawn(async move {
        while woken.recv().await.is_ok() {
            tell_saved().await;
        }
    });
    let mut changes = settings;
    while let Some(Ok(message)) = changes.next().await {
        let header = message.header();
        if header
            .interface()
            .is_some_and(|name| name.starts_with(SETTINGS_INTERFACE))
        {
            let _ = wake.try_send(());
        }
    }
}

async fn tell_portal() {
    let Ok(manager) = proxy::<NetworkManagerProxy>(MANAGER_PATH).await else {
        return;
    };
    if let Ok(state) = timed(PROPERTY_TIME, manager.connectivity()).await {
        tell(&json!({ "portal": state == PORTAL }));
    }
}

async fn tell_saved() {
    match saved().await {
        Ok(networks) => tell(&json!({ "saved": networks })),
        Err(error) => eprintln!("connection-agent: the saved networks: {error}"),
    }
}

/// The saved Wi-Fi networks, by SSID: {"uuid", "metered"}.
async fn saved() -> Result<Map<String, Value>, Failed> {
    let all = proxy::<SavedConnectionsProxy>(SETTINGS_PATH).await?;
    let mut networks = Map::new();
    for path in timed(CALL_TIME, all.list_connections()).await? {
        let Ok(connection) = proxy::<ConnectionProxy>(&path).await else {
            continue;
        };
        if let Ok(settings) = timed(CALL_TIME, connection.get_settings()).await
            && let Some((ssid, network)) = network(&settings)
        {
            networks.insert(ssid, network);
        }
    }
    Ok(networks)
}

/// A saved connection as the shell lists it, if it is a Wi-Fi network's:
/// its SSID, its UUID, and whether the person marked it metered.
fn network(settings: &Settings) -> Option<(String, Value)> {
    let value = |group: &str, key: &str| settings.get(group)?.get(key);
    if String::try_from(&**value("connection", "type")?).ok()? != "802-11-wireless" {
        return None;
    }
    let ssid: Vec<u8> = Vec::try_from(value("802-11-wireless", "ssid")?.try_clone().ok()?).ok()?;
    let uuid = String::try_from(&**value("connection", "uuid")?).ok()?;
    let metered = value("connection", "metered").and_then(|v| i32::try_from(&**v).ok()) == Some(METERED);
    let ssid = String::from_utf8_lossy(&ssid).into_owned();
    (!ssid.is_empty()).then(|| (ssid, json!({ "uuid": uuid, "metered": metered })))
}

/// Marks the saved connection metered, or not; its settings' signal then
/// tells the shell (watch). NetworkManager keeps its secrets, which an update
/// without them leaves as they were.
pub async fn meter(uuid: String, on: bool) {
    if let Err(error) = set_metered(&uuid, on).await {
        eprintln!("connection-agent: marking {uuid} metered: {error}");
        tell_saved().await;
    }
}

async fn set_metered(uuid: &str, on: bool) -> Result<(), Failed> {
    let all = proxy::<SavedConnectionsProxy>(SETTINGS_PATH).await?;
    let path = timed(CALL_TIME, all.get_connection_by_uuid(uuid)).await?;
    let connection = proxy::<ConnectionProxy>(&path).await?;
    let mut settings = timed(CALL_TIME, connection.get_settings()).await?;
    let metered = Variant::from(if on { METERED } else { NOT_METERED });
    settings
        .entry("connection".into())
        .or_default()
        .insert("metered".into(), metered.try_into().map_err(zbus::Error::from)?);
    timed(CALL_TIME, connection.update(settings)).await
}

#[cfg(test)]
mod tests {
    use super::*;

    fn settings(values: &[(&str, &str, Variant<'static>)]) -> Settings {
        let mut settings = Settings::new();
        for (group, key, value) in values {
            let value = OwnedVariant::try_from(value.clone()).unwrap();
            settings
                .entry(group.to_string())
                .or_default()
                .insert(key.to_string(), value);
        }
        settings
    }

    #[test]
    fn a_wifi_network_is_listed_by_its_ssid_metered_only_when_marked() {
        let home = settings(&[
            ("connection", "type", Variant::from("802-11-wireless")),
            ("connection", "uuid", Variant::from("u-1")),
            ("connection", "metered", Variant::from(METERED)),
            ("802-11-wireless", "ssid", Variant::from(b"Home".to_vec())),
        ]);
        assert_eq!(
            network(&home),
            Some(("Home".into(), json!({"uuid": "u-1", "metered": true})))
        );
        // NetworkManager's guess (3) is not the person's choice; none is not metered.
        for metered in [Some(3), Some(NOT_METERED), None] {
            let mut cafe = vec![
                ("connection", "type", Variant::from("802-11-wireless")),
                ("connection", "uuid", Variant::from("u-2")),
                ("802-11-wireless", "ssid", Variant::from(b"Cafe".to_vec())),
            ];
            if let Some(value) = metered {
                cafe.push(("connection", "metered", Variant::from(value)));
            }
            assert_eq!(network(&settings(&cafe)).unwrap().1["metered"], false);
        }
    }

    #[test]
    fn other_connections_and_nameless_networks_are_not_listed() {
        let wired = settings(&[
            ("connection", "type", Variant::from("802-3-ethernet")),
            ("connection", "uuid", Variant::from("u-3")),
        ]);
        assert_eq!(network(&wired), None);
        let nameless = settings(&[
            ("connection", "type", Variant::from("802-11-wireless")),
            ("connection", "uuid", Variant::from("u-4")),
            ("802-11-wireless", "ssid", Variant::from(Vec::<u8>::new())),
        ]);
        assert_eq!(network(&nameless), None);
    }
}
