mod app;
mod desktop;

fn main() -> cosmic::iced::Result {
    cosmic::applet::run::<app::EonDrawer>(())
}
