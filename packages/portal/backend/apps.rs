// Applications, as the portal shows them: their names and icons, from their
// desktop entries; and the icons applications send.

use std::io::Read;

use gio::prelude::*;
use glib::Variant;

use crate::translations::tr;

/// The application's desktop entry, if it has one.
pub fn app_info(app_id: &str) -> Option<gio_unix::DesktopAppInfo> {
    if app_id.is_empty() {
        None
    } else {
        gio_unix::DesktopAppInfo::new(&format!("{app_id}.desktop"))
    }
}

pub fn app_name(app_id: &str) -> String {
    match app_info(app_id) {
        Some(info) => info.display_name().to_string(),
        None if !app_id.is_empty() => app_id.to_string(),
        None => tr("An application"),
    }
}

/// Opens the application.
pub fn launch(app_id: &str) {
    if let Some(info) = app_info(app_id) {
        let _ = info.launch(&[], gio::AppLaunchContext::NONE);
    }
}

/// The application's icon, by name or path, as the shell finds it.
pub fn app_icon(app_id: &str) -> String {
    let Some(icon) = app_info(app_id).and_then(|info| info.icon()) else {
        return String::new();
    };
    if let Some(themed) = icon.downcast_ref::<gio::ThemedIcon>() {
        return themed.names().first().map(|n| n.to_string()).unwrap_or_default();
    }
    if let Some(file) = icon.downcast_ref::<gio::FileIcon>() {
        return file
            .file()
            .path()
            .map(|p| p.to_string_lossy().into_owned())
            .unwrap_or_default();
    }
    String::new()
}

/// A serialized icon, as applications send them: its name, or its image,
/// kept in the runtime directory, as a path.
pub fn icon_of(serialized: &Variant, invocation: &gio::DBusMethodInvocation) -> (String, String) {
    if serialized.type_().as_str() != "(sv)" {
        return Default::default();
    }
    let kind = serialized.child_value(0).str().unwrap_or_default().to_string();
    let Some(value) = serialized.child_value(1).as_variant() else {
        return Default::default();
    };
    let data = match kind.as_str() {
        "themed" => {
            let names = value.get::<Vec<String>>().unwrap_or_default();
            return (names.into_iter().next().unwrap_or_default(), String::new());
        }
        "bytes" => value.fixed_array::<u8>().map(<[u8]>::to_vec).unwrap_or_default(),
        "file-descriptor" => {
            let read = || -> Option<Vec<u8>> {
                let fds = invocation.message().unix_fd_list()?;
                let fd = fds.get(value.get::<glib::variant::Handle>()?.0).ok()?;
                let mut data = Vec::new();
                std::fs::File::from(fd).read_to_end(&mut data).ok()?;
                Some(data)
            };
            match read() {
                Some(data) => data,
                None => return Default::default(),
            }
        }
        _ => return Default::default(),
    };
    let checksum = glib::compute_checksum_for_data(glib::ChecksumType::Sha256, &data).unwrap_or_default();
    let path = crate::runtime().join("icons").join(&checksum[..16.min(checksum.len())]);
    if !path.exists() {
        let _ = std::fs::create_dir_all(path.parent().expect("icons' folder"));
        let _ = std::fs::write(&path, &data);
    }
    (String::new(), path.to_string_lossy().into_owned())
}
