// installerctl: command-line client of the installer backend, for tests and
// debugging. It uses the same D-Bus interface as the UI.
// Usage: installerctl [--session] capabilities
//        installerctl [--session] disks
//        installerctl [--session] networks
//        installerctl [--session] install --disk ID --user NAME --password-file FILE
//                     --recovery-key-file FILE [--real-name NAME] [--home-size BYTES]
//                     [--locale LOCALE] [--keyboard-layout LAYOUT] [--time-zone ZONE]
// --session talks to `installer-backend --simulate`. `install` erases the disk
// without asking, waits for the result, and acknowledges the recovery key.

use std::collections::HashMap;
use std::fs::{self, File, OpenOptions};
use std::io::{Read, Write};
use std::os::unix::fs::OpenOptionsExt;
use std::process::ExitCode;
use std::time::Duration;

use futures_lite::StreamExt;
use serde_json::{Value, json};
use zbus::message::Type;
use zbus::{Connection, MatchRule, Message, MessageStream, OwnedVariant, Variant};

const NAME: &str = "software.shapebit.Installer1";
const PATH: &str = "/software/shapebit/Installer1";
const USAGE: &str = "Usage: installerctl [--session] capabilities | disks | networks
       installerctl [--session] install --disk ID --user NAME --password-file FILE --recovery-key-file FILE
                    [--real-name NAME] [--home-size BYTES] [--locale LOCALE] [--keyboard-layout LAYOUT]
                    [--time-zone ZONE]";
// The install's options, and the plan's keys they set.
const OPTIONS: [(&str, &str); 9] = [
    ("--disk", "disk"),
    ("--user", "userName"),
    ("--real-name", "realName"),
    ("--home-size", "homeSize"),
    ("--locale", "locale"),
    ("--keyboard-layout", "keyboardLayout"),
    ("--time-zone", "timeZone"),
    ("--password-file", ""),
    ("--recovery-key-file", ""),
];

type Map = HashMap<String, OwnedVariant>;

fn json(value: &Variant) -> Value {
    match value {
        Variant::Bool(value) => json!(value),
        Variant::I32(value) => json!(value),
        Variant::I64(value) => json!(value),
        Variant::U32(value) => json!(value),
        Variant::U64(value) => json!(value),
        Variant::F64(value) => json!(value),
        Variant::Str(value) => json!(value.as_str()),
        Variant::Array(array) => Value::Array(array.inner().iter().map(json).collect()),
        Variant::Variant(inner) => json(inner),
        _ => Value::Null,
    }
}

/// One line of JSON.
fn print(map: &Map) {
    let object: serde_json::Map<String, Value> = map.iter().map(|(key, value)| (key.clone(), json(value))).collect();
    println!("{}", Value::Object(object));
}

async fn call<B>(connection: &Connection, method: &str, body: &B) -> Result<Message, String>
where
    B: serde::Serialize + zbus::DynamicType,
{
    connection
        .call_method(Some(NAME), PATH, Some(NAME), method, body)
        .await
        .map_err(|error| match error {
            zbus::Error::MethodError(_, Some(message), _) => message,
            error => error.to_string(),
        })
}

/// The file descriptor that the reply carries.
fn file(reply: Message) -> Result<File, String> {
    let fd: zbus::OwnedFd = reply.body().deserialize().map_err(|error| error.to_string())?;
    Ok(File::from(std::os::fd::OwnedFd::from(fd)))
}

async fn install(connection: &Connection, options: &HashMap<&str, String>) -> Result<(), String> {
    let option = |name: &str| options.get(name).cloned().unwrap_or_default();
    let mut password = fs::read(option("--password-file"));
    let key_file = OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o600)
        .open(option("--recovery-key-file"));
    let (Ok(password), Ok(mut key_file)) = (password.as_mut(), key_file) else {
        return Err("--password-file must be readable and --recovery-key-file writable".into());
    };
    if password.ends_with(b"\n") {
        password.pop();
    }

    let mut plan = Map::new();
    for (name, key) in OPTIONS.iter().filter(|(_, key)| !key.is_empty()) {
        let Some(value) = options.get(name) else { continue };
        let value = match *key {
            "homeSize" => Variant::from(value.parse::<u64>().map_err(|_| "--home-size takes bytes")?),
            _ => Variant::from(value.as_str()),
        };
        plan.insert(key.to_string(), value.try_into().expect("no file descriptor"));
    }
    call(connection, "SetPlan", &(plan,)).await?;
    // The reply holds the other copy of the write end; the backend sees the
    // end of the password only when both are closed.
    let mut secret = file(call(connection, "OpenSecret", &("owner-password",)).await?)?;
    secret.write_all(password).map_err(|_| "could not send the password")?;
    drop(secret);

    let rule = MatchRule::builder()
        .msg_type(Type::Signal)
        .interface(NAME)
        .path(PATH)
        .build();
    let mut signals = MessageStream::for_match_rule(rule.map_err(|e| e.to_string())?, connection, None)
        .await
        .map_err(|error| error.to_string())?;
    call(connection, "Install", &(option("--disk"),)).await?;
    while let Some(Ok(signal)) = signals.next().await {
        let header = signal.header();
        match header.member().map(|member| member.as_str()) {
            Some("PhaseChanged") => {
                let phase: String = signal.body().deserialize().map_err(|error| error.to_string())?;
                println!("{phase}");
                if phase == "awaiting-acknowledgement" {
                    let mut key = Vec::new();
                    file(call(connection, "TakeRecoveryKey", &()).await?)?
                        .read_to_end(&mut key)
                        .map_err(|_| "could not read the recovery key")?;
                    key_file
                        .write_all(&key)
                        .map_err(|_| "could not save the recovery key")?;
                    call(connection, "Acknowledge", &()).await?;
                    return Ok(());
                }
            }
            Some("Failed") => {
                let (code, message): (String, String) = signal.body().deserialize().map_err(|e| e.to_string())?;
                return Err(format!("{code}: {message}"));
            }
            _ => {}
        }
    }
    Err("the backend left".into())
}

async fn run(session: bool, command: &str, options: &HashMap<&str, String>) -> Result<(), String> {
    let builder = if session {
        zbus::connection::Builder::session()
    } else {
        zbus::connection::Builder::system()
    };
    let connection = builder
        .method_timeout(Duration::from_secs(30))
        .build()
        .await
        .map_err(|error| error.to_string())?;
    let list = |reply: Message| -> Result<Vec<Map>, String> { reply.body().deserialize().map_err(|e| e.to_string()) };
    match command {
        "capabilities" => {
            let reply = call(&connection, "GetCapabilities", &()).await?;
            print(&reply.body().deserialize().map_err(|error| error.to_string())?);
        }
        "disks" => list(call(&connection, "ListDisks", &()).await?)?.iter().for_each(print),
        "networks" => list(call(&connection, "ListNetworks", &()).await?)?
            .iter()
            .for_each(print),
        _ => install(&connection, options).await?,
    }
    Ok(())
}

fn main() -> ExitCode {
    let mut arguments = std::env::args().skip(1);
    let (mut session, mut command, mut options) = (false, None, HashMap::new());
    while let Some(argument) = arguments.next() {
        if argument == "--session" {
            session = true;
        } else if let Some((name, _)) = OPTIONS.iter().find(|(name, _)| *name == argument) {
            let Some(value) = arguments.next() else { break };
            options.insert(*name, value);
        } else if command.is_none() && !argument.starts_with('-') {
            command = Some(argument);
        } else {
            command = None;
            break;
        }
    }
    let Some(command) = command.filter(|c| ["capabilities", "disks", "networks", "install"].contains(&c.as_str()))
    else {
        eprintln!("{USAGE}");
        return ExitCode::from(2);
    };
    match zbus::block_on(run(session, &command, &options)) {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("error: {error}");
            ExitCode::FAILURE
        }
    }
}
