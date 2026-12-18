use std::os::unix::{
    fs::FileTypeExt,
    io::{FromRawFd, RawFd},
    net::UnixStream,
};
use std::path::PathBuf;

use cosmic::cctk::wayland_client::Connection;

mod app;
mod notifications;
mod ring;
mod telemetry;
mod wayland;

pub fn connect_host_wayland() -> Option<Connection> {
    if let Some(conn) = std::env::var("X_PRIVILEGED_WAYLAND_SOCKET")
        .ok()
        .and_then(|fd| fd.parse::<RawFd>().ok())
        .map(|fd| unsafe { UnixStream::from_raw_fd(fd) })
        .and_then(|stream| Connection::from_socket(stream).ok())
    {
        return Some(conn);
    }

    let runtime_dir = std::env::var("XDG_RUNTIME_DIR")
        .ok()
        .filter(|s| !s.is_empty());

    // Direct host Wayland display fallback (bypasses WAYLAND_SOCKET panel proxy).
    if let Ok(display) = std::env::var("WAYLAND_DISPLAY")
        && !display.is_empty()
    {
        let path = if display.starts_with('/') {
            Some(PathBuf::from(&display))
        } else {
            runtime_dir.as_deref().map(|dir| PathBuf::from(dir).join(&display))
        };
        if let Some(p) = path
            && let Ok(stream) = UnixStream::connect(p)
            && let Ok(conn) = Connection::from_socket(stream)
        {
            return Some(conn);
        }
    }

    // Last-resort scan for host compositor socket ($XDG_RUNTIME_DIR/wayland-*).
    if let Some(dir) = runtime_dir
        && let Ok(entries) = std::fs::read_dir(&dir)
    {
        let mut candidates: Vec<PathBuf> = entries
            .flatten()
            .filter_map(|e| {
                let name = e.file_name().into_string().ok()?;
                if !name.starts_with("wayland-") || name.ends_with(".lock") {
                    return None;
                }
                let meta = e.metadata().ok()?;
                meta.file_type().is_socket().then(|| e.path())
            })
            .collect();
        candidates.sort();
        for p in candidates {
            if let Ok(stream) = UnixStream::connect(&p)
                && let Ok(conn) = Connection::from_socket(stream)
            {
                return Some(conn);
            }
        }
    }

    None
}

fn main() -> cosmic::iced::Result {
    let wayland_connection = connect_host_wayland();
    cosmic::applet::run::<app::EonHub>(app::Flags { wayland_connection })
}
