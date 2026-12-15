use std::os::unix::{
    io::{FromRawFd, RawFd},
    net::UnixStream,
};

use cosmic::cctk::wayland_client::Connection;

mod app;
mod ring;
mod telemetry;
mod wayland;

fn main() -> cosmic::iced::Result {
    let wayland_connection = std::env::var("X_PRIVILEGED_WAYLAND_SOCKET")
        .ok()
        .and_then(|fd| fd.parse::<RawFd>().ok())
        .map(|fd| unsafe { UnixStream::from_raw_fd(fd) })
        .and_then(|stream| Connection::from_socket(stream).ok());

    cosmic::applet::run::<app::EonHub>(app::Flags { wayland_connection })
}
