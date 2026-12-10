// installer-backend: the privileged half of the installer, on D-Bus as
// interface/software.shapebit.Installer.xml says.
// Usage: installer-backend             on the system bus, installs for real
//        installer-backend --simulate  on the session bus, changes nothing

mod command;
mod disks;
mod engine;
mod installer;
mod simulation;
mod system;

use std::collections::HashMap;
use std::process::ExitCode;

use async_channel::Receiver;
use zbus::object_server::SignalEmitter;
use zbus::{OwnedVariant, Variant, interface};

use command::Failure;
use engine::{COMPLETED, Engine, Event};
use installer::Installer;

pub const NAME: &str = "software.shapebit.Installer";
const PATH: &str = "/software/shapebit/Installer";

/// a{sv}
type Map = HashMap<String, OwnedVariant>;

fn variant<'a>(value: impl Into<Variant<'a>>) -> OwnedVariant {
    value.into().try_into().expect("no file descriptor")
}

fn map<const N: usize>(entries: [(&str, OwnedVariant); N]) -> Map {
    entries
        .into_iter()
        .map(|(key, value)| (key.to_string(), value))
        .collect()
}

/// A plan's values as text, as Installer::set_plan takes them.
fn texts(plan: Map) -> HashMap<String, String> {
    let text = |value: &Variant| match value {
        Variant::Str(text) => text.to_string(),
        Variant::U64(number) => number.to_string(),
        Variant::I64(number) => number.to_string(),
        Variant::U32(number) => number.to_string(),
        Variant::I32(number) => number.to_string(),
        _ => String::new(),
    };
    plan.into_iter().map(|(key, value)| (key, text(&value))).collect()
}

struct Service(Installer);

impl Service {
    /// Signals the phase if it is no longer before.
    async fn changed(&self, before: &str, emitter: &SignalEmitter<'_>) {
        if self.0.phase() != before {
            let _ = Self::announce_phase(emitter, self.0.phase()).await;
        }
    }
}

#[interface(name = "software.shapebit.Installer")]
impl Service {
    #[zbus(property)]
    fn phase(&self) -> String {
        self.0.phase().into()
    }

    fn get_capabilities(&self) -> Map {
        let machine = self.0.capabilities();
        map([
            ("uefi", variant(machine.uefi)),
            ("secureBoot", variant(machine.secure_boot)),
            ("setupMode", variant(machine.setup_mode)),
            ("tpm2", variant(machine.tpm2)),
            ("locales", variant(machine.locales)),
        ])
    }

    fn list_disks(&self) -> Result<Vec<Map>, Failure> {
        let disks = self.0.disks()?;
        Ok(disks
            .into_iter()
            .map(|disk| {
                map([
                    ("eligible", variant(disk.eligible())),
                    ("id", variant(disk.id)),
                    ("path", variant(disk.path)),
                    ("model", variant(disk.model)),
                    ("transport", variant(disk.transport)),
                    ("size", variant(disk.size)),
                    ("removable", variant(disk.removable)),
                    ("reason", variant(disk.reason)),
                ])
            })
            .collect())
    }

    fn list_networks(&self) -> Vec<Map> {
        let networks = self.0.networks().into_iter();
        networks
            .map(|network| {
                map([
                    ("ssid", variant(network.ssid)),
                    ("strength", variant(network.strength)),
                    ("security", variant(network.security)),
                    ("connected", variant(network.connected)),
                ])
            })
            .collect()
    }

    fn connect_network(&mut self, ssid: &str) -> Result<(), Failure> {
        self.0.connect_network(ssid)
    }

    async fn set_plan(&mut self, plan: Map, #[zbus(signal_emitter)] emitter: SignalEmitter<'_>) -> Result<(), Failure> {
        let before = self.0.phase();
        let result = self.0.set_plan(&texts(plan));
        self.changed(before, &emitter).await;
        result
    }

    fn open_secret(&mut self, kind: &str) -> Result<zbus::OwnedFd, Failure> {
        self.0.open_secret(kind).map(Into::into)
    }

    async fn install(
        &mut self,
        disk_id: &str,
        #[zbus(signal_emitter)] emitter: SignalEmitter<'_>,
    ) -> Result<(), Failure> {
        let before = self.0.phase();
        let result = self.0.install(disk_id);
        self.changed(before, &emitter).await;
        result
    }

    fn cancel(&mut self) -> Result<(), Failure> {
        self.0.cancel()
    }

    fn take_recovery_key(&mut self) -> Result<zbus::OwnedFd, Failure> {
        self.0.take_recovery_key().map(Into::into)
    }

    async fn acknowledge(&mut self, #[zbus(signal_emitter)] emitter: SignalEmitter<'_>) -> Result<(), Failure> {
        self.0.acknowledge()?;
        let _ = Self::announce_phase(&emitter, COMPLETED).await;
        let _ = Self::completed(&emitter).await;
        Ok(())
    }

    fn reboot(&mut self) -> Result<(), Failure> {
        self.0.reboot()
    }

    // Not phase_changed, which the property Phase has.
    #[zbus(signal, name = "PhaseChanged")]
    async fn announce_phase(emitter: &SignalEmitter<'_>, phase: &str) -> zbus::Result<()>;

    #[zbus(signal)]
    async fn failed(emitter: &SignalEmitter<'_>, code: &str, message: &str) -> zbus::Result<()>;

    #[zbus(signal)]
    async fn completed(emitter: &SignalEmitter<'_>) -> zbus::Result<()>;
}

async fn serve(installer: Installer, events: Receiver<Event>, simulate: bool) -> zbus::Result<()> {
    let builder = if simulate {
        zbus::connection::Builder::session()
    } else {
        zbus::connection::Builder::system()
    };
    let connection = builder.name(NAME).serve_at(PATH, Service(installer)).build().await?;
    let service = connection.object_server().interface::<_, Service>(PATH).await?;
    // What the installation reports, in order.
    while let Ok(event) = events.recv().await {
        let mut state = service.get_mut().await;
        let emitter = service.signal_emitter();
        let before = state.0.phase();
        let failed = state.0.apply(event);
        state.changed(before, emitter).await;
        if let Some(failure) = failed {
            Service::failed(emitter, &failure.code, &failure.message).await?;
        }
    }
    Ok(())
}

fn main() -> ExitCode {
    let simulate = std::env::args().any(|argument| argument == "--simulate");
    let engine: Box<dyn Engine> = if simulate {
        Box::new(simulation::Simulation::from_env())
    } else {
        Box::new(system::System::default())
    };
    let (sender, events) = async_channel::unbounded();
    match zbus::block_on(serve(Installer::new(engine, sender), events, simulate)) {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("Could not serve on D-Bus: {error}");
            ExitCode::FAILURE
        }
    }
}
