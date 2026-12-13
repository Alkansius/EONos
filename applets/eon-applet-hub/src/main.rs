mod app;
mod ring;
mod telemetry;

fn main() -> cosmic::iced::Result {
    cosmic::applet::run::<app::EonHub>(())
}
