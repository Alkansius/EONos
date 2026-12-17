mod app;
mod calc;
mod desktop;

fn main() -> cosmic::iced::Result {
    cosmic::applet::run::<app::EonDrawer>(())
}
