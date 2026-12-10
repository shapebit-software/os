//! How an extension runs: in bubblewrap, within a systemd scope's limits
//! (README.md). With no permission it has the system's programs, read-only,
//! its own folder, read-only, and its data folder as its home, and no
//! network, no D-Bus, none of the person's files, no other process, and no
//! capability; each permission it was given adds one thing.

use crate::manifest::{Manifest, Permission};
use std::path::Path;

/// The limits of one extension's scope.
const LIMITS: [&str; 3] = ["MemoryMax=256M", "CPUQuota=25%", "TasksMax=64"];

/// What of /etc a program needs to run, and to reach the network: nothing
/// of the person's or of the system's secrets.
const ETC: [&str; 9] = [
    "/etc/ld.so.cache",
    "/etc/localtime",
    "/etc/fonts",
    "/etc/resolv.conf",
    "/etc/hosts",
    "/etc/nsswitch.conf",
    "/etc/ssl",
    "/etc/pki",
    "/etc/crypto-policies",
];

/// The programs that the compositor lets see the screen, by their path
/// (packages/windows/compositor/hyprland.lua): with a window, an extension
/// could run one, or load its own code into one, so they are empty files.
const SEES_THE_SCREEN: [&str; 3] = [
    "/usr/bin/grim",
    "/usr/bin/wf-recorder",
    "/usr/libexec/xdg-desktop-portal-hyprland",
];

/// What the sandbox takes from the session.
pub struct Session<'a> {
    pub home: &'a Path,
    pub runtime: &'a Path,
    pub wayland: &'a str,
    pub lang: &'a str,
    /// LC_MESSAGES and LANGUAGE, the person's language, so that an extension
    /// speaks it; empty when the session has none.
    pub messages: &'a str,
    pub language: &'a str,
}

fn push(args: &mut Vec<String>, items: &[&str]) {
    args.extend(items.iter().map(|s| s.to_string()));
}

/// The command that runs an extension: systemd-run, bwrap, then its program.
/// Its scope is bound to the host's unit, when there is one, so that it
/// stops with the host.
pub fn command(manifest: &Manifest, data: &Path, session: &Session, unit: Option<&str>) -> Vec<String> {
    let mut args = vec!["systemd-run".to_string()];
    push(&mut args, &["--user", "--scope", "--quiet", "--collect"]);
    args.push(format!("--description=Extension {}", manifest.id));
    for limit in LIMITS {
        push(&mut args, &["-p", limit]);
    }
    if let Some(unit) = unit {
        args.push("-p".into());
        args.push(format!("BindsTo={unit}"));
    }
    push(
        &mut args,
        &[
            "--",
            "bwrap",
            "--unshare-all",
            // Nor a namespace of its own, where it could mount a program of
            // its own where one that sees the screen is.
            "--unshare-user",
            "--disable-userns",
            "--die-with-parent",
            "--new-session",
            "--cap-drop",
            "ALL",
        ],
    );
    push(
        &mut args,
        &[
            "--ro-bind",
            "/usr",
            "/usr",
            "--symlink",
            "usr/bin",
            "/bin",
            "--symlink",
            "usr/sbin",
            "/sbin",
            "--symlink",
            "usr/lib",
            "/lib",
            "--symlink",
            "usr/lib64",
            "/lib64",
        ],
    );
    for path in ETC {
        push(&mut args, &["--ro-bind-try", path, path]);
    }
    push(
        &mut args,
        &["--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp", "--tmpfs", "/run"],
    );
    let folder = manifest.folder.display().to_string();
    push(
        &mut args,
        &[
            "--ro-bind",
            &folder,
            "/app",
            "--bind",
            &data.display().to_string(),
            "/data",
        ],
    );
    push(
        &mut args,
        &[
            "--chdir",
            "/app",
            "--clearenv",
            "--setenv",
            "PATH",
            "/usr/bin",
            "--setenv",
            "HOME",
            "/data",
            "--setenv",
            "XDG_DATA_HOME",
            "/data",
            "--setenv",
            "XDG_CONFIG_HOME",
            "/data/config",
            "--setenv",
            "XDG_CACHE_HOME",
            "/data/cache",
            "--setenv",
            "LANG",
            session.lang,
            "--setenv",
            "PYTHONDONTWRITEBYTECODE",
            "1",
        ],
    );
    for (name, value) in [("LC_MESSAGES", session.messages), ("LANGUAGE", session.language)] {
        if !value.is_empty() {
            push(&mut args, &["--setenv", name, value]);
        }
    }
    for permission in &manifest.permissions {
        match permission {
            Permission::Network => push(&mut args, &["--share-net"]),
            Permission::Window => {
                let socket = session.runtime.join(session.wayland).display().to_string();
                push(
                    &mut args,
                    &[
                        "--dir",
                        "/run/user",
                        "--ro-bind",
                        &socket,
                        "/run/user/wayland-0",
                        "--setenv",
                        "XDG_RUNTIME_DIR",
                        "/run/user",
                        "--setenv",
                        "WAYLAND_DISPLAY",
                        "wayland-0",
                    ],
                );
                for program in SEES_THE_SCREEN {
                    push(&mut args, &["--ro-bind-try", "/dev/null", program]);
                }
            }
            Permission::Files { folder, write } => {
                let path = session.home.join(folder).display().to_string();
                let at = format!("/data/{folder}");
                push(
                    &mut args,
                    &[if *write { "--bind-try" } else { "--ro-bind-try" }, &path, &at],
                );
            }
        }
    }
    let exec = manifest.exec.strip_prefix(&manifest.folder).unwrap_or(&manifest.exec);
    args.push("--".into());
    args.push(Path::new("/app").join(exec).display().to_string());
    args
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::PathBuf;

    fn manifest(permissions: Vec<Permission>) -> Manifest {
        Manifest {
            id: "org.example.weather".into(),
            name: "Weather".into(),
            version: "1".into(),
            folder: PathBuf::from("/home/ann/.local/share/shapebit/extensions/org.example.weather"),
            exec: PathBuf::from("/home/ann/.local/share/shapebit/extensions/org.example.weather/weather.py"),
            permissions,
        }
    }

    fn session() -> Session<'static> {
        Session {
            home: Path::new("/home/ann"),
            runtime: Path::new("/run/user/1000"),
            wayland: "wayland-1",
            lang: "C.UTF-8",
            messages: "",
            language: "",
        }
    }

    fn joined(args: &[String]) -> String {
        args.join(" ")
    }

    #[test]
    fn with_no_permission_it_has_nothing_of_the_persons() {
        let args = command(
            &manifest(vec![]),
            Path::new("/data-dir"),
            &session(),
            Some("shapebit-extension-host.service"),
        );
        let line = joined(&args);
        assert!(line.starts_with("systemd-run --user --scope"));
        assert!(line.contains("MemoryMax=256M") && line.contains("CPUQuota=25%") && line.contains("TasksMax=64"));
        assert!(line.contains("--unshare-all") && line.contains("--cap-drop ALL") && line.contains("--clearenv"));
        assert!(!line.contains("--share-net"));
        // Of the home, only its own folder, read-only.
        assert_eq!(line.matches("/home/ann").count(), 1);
        assert!(line.contains("--ro-bind /home/ann/.local/share/shapebit/extensions/org.example.weather /app"));
        assert!(!line.contains("wayland"));
        assert!(line.contains("--unshare-user --disable-userns"));
        assert!(!line.contains("bus"));
        assert!(line.contains("BindsTo=shapebit-extension-host.service"));
        assert!(line.ends_with("-- /app/weather.py"));
    }

    #[test]
    fn each_permission_adds_its_one_thing() {
        let args = command(
            &manifest(vec![
                Permission::Network,
                Permission::Window,
                Permission::Files {
                    folder: "Music".into(),
                    write: true,
                },
                Permission::Files {
                    folder: "Documents".into(),
                    write: false,
                },
            ]),
            Path::new("/data-dir"),
            &session(),
            None,
        );
        let line = joined(&args);
        assert!(line.contains("--share-net"));
        assert!(line.contains("--ro-bind /run/user/1000/wayland-1 /run/user/wayland-0"));
        assert!(line.contains("--ro-bind-try /dev/null /usr/bin/grim"));
        assert!(line.contains("--bind-try /home/ann/Music /data/Music"));
        assert!(line.contains("--ro-bind-try /home/ann/Documents /data/Documents"));
    }

    #[test]
    fn it_speaks_the_persons_language() {
        let line = joined(&command(&manifest(vec![]), Path::new("/data-dir"), &session(), None));
        assert!(line.contains("--setenv LANG C.UTF-8"));
        assert!(!line.contains("LC_MESSAGES") && !line.contains("LANGUAGE"));
        let polish = Session {
            messages: "pl_PL.UTF-8",
            language: "pl:en",
            ..session()
        };
        let line = joined(&command(&manifest(vec![]), Path::new("/data-dir"), &polish, None));
        assert!(line.contains("--setenv LC_MESSAGES pl_PL.UTF-8") && line.contains("--setenv LANGUAGE pl:en"));
    }
}
