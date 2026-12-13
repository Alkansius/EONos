use cosmic::iced::platform_specific::shell::wayland::commands::popup::{destroy_popup, get_popup};
use cosmic::iced::widget::{column, container, image, row};
use cosmic::iced::{Alignment, Border, Color, Length, Limits, Padding, window};
use cosmic::iced::border::Radius;
use cosmic::prelude::*;
use cosmic::theme;
use cosmic::widget::{self, Id, button, icon, scrollable, space, text};

use crate::desktop::{self, AppEntry};

const APPS_BTN_PNG: &[u8] = include_bytes!("../../../assets/eon-apps-button.png");
const CYAN: Color = Color::from_rgb(0.216, 0.780, 0.788);
const BADGE_BG: Color = Color::from_rgba(0.08, 0.10, 0.125, 0.90);

pub struct EonDrawer {
    core: cosmic::Core,
    popup: Option<window::Id>,
    apps: Vec<AppEntry>,
    query: String,
    search_id: Id,
    popup_autosize_id: Id,
    btn_handle: image::Handle,
    is_uk: bool,
}

impl Default for EonDrawer {
    fn default() -> Self {
        Self {
            core: cosmic::Core::default(),
            popup: None,
            apps: desktop::load_applications(),
            query: String::new(),
            search_id: Id::new("eon-drawer-search"),
            popup_autosize_id: Id::new("eon-drawer-popup-autosize"),
            btn_handle: image::Handle::from_bytes(APPS_BTN_PNG),
            is_uk: desktop::is_ukrainian_locale(),
        }
    }
}

#[derive(Debug, Clone)]
pub enum Message {
    TogglePopup,
    PopupClosed(window::Id),
    QueryChanged(String),
    LaunchIndex(usize),
    LaunchFirst,
}

impl cosmic::Application for EonDrawer {
    type Executor = cosmic::executor::Default;
    type Flags = ();
    type Message = Message;

    const APP_ID: &'static str = "org.eonos.AppletDrawer";

    fn core(&self) -> &cosmic::Core {
        &self.core
    }

    fn core_mut(&mut self) -> &mut cosmic::Core {
        &mut self.core
    }

    fn init(
        core: cosmic::Core,
        _flags: Self::Flags,
    ) -> (Self, Task<cosmic::Action<Self::Message>>) {
        (
            Self {
                core,
                ..Default::default()
            },
            Task::none(),
        )
    }

    fn on_close_requested(&self, id: window::Id) -> Option<Self::Message> {
        Some(Message::PopupClosed(id))
    }

    fn update(&mut self, message: Self::Message) -> Task<cosmic::Action<Self::Message>> {
        match message {
            Message::TogglePopup => {
                if let Some(id) = self.popup.take() {
                    self.query.clear();
                    return destroy_popup(id);
                }
                let Some(main_id) = self.core.main_window_id() else {
                    return Task::none();
                };
                self.apps = desktop::load_applications();
                self.query.clear();

                let new_id = window::Id::unique();
                self.popup.replace(new_id);
                let mut popup_settings =
                    self.core
                        .applet
                        .get_popup_settings(main_id, new_id, None, None, None);
                popup_settings.positioner.size_limits = Limits::NONE
                    .min_width(372.0)
                    .max_width(372.0)
                    .min_height(480.0)
                    .max_height(1000.0);
                return Task::batch([
                    get_popup(popup_settings),
                    widget::text_input::focus(self.search_id.clone()),
                ]);
            }
            Message::PopupClosed(id) => {
                if self.popup.as_ref() == Some(&id) {
                    self.popup = None;
                    self.query.clear();
                }
            }
            Message::QueryChanged(q) => {
                self.query = q;
            }
            Message::LaunchIndex(idx) => {
                let filtered = desktop::filter_and_rank(&self.apps, &self.query);
                if let Some(app) = filtered.get(idx) {
                    desktop::launch_app(app);
                    self.query.clear();
                    if let Some(id) = self.popup.take() {
                        return destroy_popup(id);
                    }
                }
            }
            Message::LaunchFirst => {
                let filtered = desktop::filter_and_rank(&self.apps, &self.query);
                if let Some(app) = filtered.first() {
                    desktop::launch_app(app);
                    self.query.clear();
                    if let Some(id) = self.popup.take() {
                        return destroy_popup(id);
                    }
                }
            }
        }
        Task::none()
    }

    fn view(&self) -> Element<'_, Self::Message> {
        let in_overflow = self
            .core
            .applet
            .suggested_bounds
            .as_ref()
            .is_some_and(|c| c.width > 0.0 && c.height > 0.0);

        let icon_side = if in_overflow { 28.0 } else { 40.0 };
        let img = image(self.btn_handle.clone())
            .width(Length::Fixed(icon_side))
            .height(Length::Fixed(icon_side));

        let btn = button::custom(
            container(img)
                .width(Length::Fixed(icon_side + 4.0))
                .height(Length::Fixed(icon_side + 4.0))
                .center_x(Length::Fixed(icon_side + 4.0))
                .center_y(Length::Fixed(icon_side + 4.0)),
        )
        .on_press(Message::TogglePopup)
        .padding(2)
        .class(theme::Button::AppletIcon);

        if in_overflow {
            btn.into()
        } else {
            let padded = container(btn).padding(Padding {
                top: 4.0,
                right: 0.0,
                bottom: 8.0,
                left: 0.0,
            });
            self.core.applet.autosize_window(padded).into()
        }
    }

    fn view_window(&self, _id: window::Id) -> Element<'_, Self::Message> {
        let title = if self.is_uk {
            "Програми"
        } else {
            "Applications"
        };
        let placeholder = if self.is_uk {
            "Пошук програм..."
        } else {
            "Search anywhere"
        };
        let empty_lbl = if self.is_uk {
            "Нічого не знайдено"
        } else {
            "No matching applications"
        };

        let header = container(text(title).size(15).class(theme::Text::Color(Color::WHITE)))
            .center_x(Length::Fill)
            .padding([4, 0]);

        let filtered = desktop::filter_and_rank(&self.apps, &self.query);
        let grid_body: Element<'_, Message> = if filtered.is_empty() {
            container(
                text(empty_lbl)
                    .size(13)
                    .class(theme::Text::Color(Color::from_rgba(0.84, 0.88, 0.90, 0.65))),
            )
            .width(Length::Fill)
            .height(Length::Fill)
            .center_x(Length::Fill)
            .center_y(Length::Fill)
            .into()
        } else {
            let mut rows_col = column![].spacing(12).padding([4, 4]);
            for (row_idx, chunk) in filtered.chunks(4).enumerate() {
                let mut r = row![].spacing(8).align_y(Alignment::Start);
                for (col_idx, app) in chunk.iter().enumerate() {
                    let flat_idx = row_idx * 4 + col_idx;
                    r = r.push(app_grid_tile(app, flat_idx));
                }
                for _ in chunk.len()..4 {
                    r = r.push(space::horizontal().width(Length::Fixed(76.0)));
                }
                rows_col = rows_col.push(r);
            }
            scrollable::vertical(rows_col).height(Length::Fill).into()
        };

        let search_field = widget::search_input(placeholder, &self.query)
            .id(self.search_id.clone())
            .on_input(Message::QueryChanged)
            .on_submit(|_| Message::LaunchFirst)
            .style(search_input_style())
            .size(13)
            .width(Length::Fill);

        let root = column![header, grid_body, search_field]
            .spacing(10)
            .padding([12, 10])
            .width(Length::Fixed(356.0))
            .height(Length::Fixed(640.0));

        let panel_card = container(root).style(|_| container::Style {
            background: Some(Color::from_rgba(0.04, 0.055, 0.075, 0.92).into()),
            text_color: Some(Color::WHITE),
            icon_color: Some(Color::WHITE),
            border: Border {
                radius: 14.0.into(),
                width: 1.0,
                color: Color::from_rgba(0.216, 0.780, 0.788, 0.30),
            },
            ..Default::default()
        });

        let framed = container(panel_card)
            .padding(Padding {
                top: 10.0,
                right: 10.0,
                bottom: 10.0,
                left: 6.0,
            })
            .style(|_| container::Style::default());

        widget::autosize::autosize(framed, self.popup_autosize_id.clone())
            .limits(
                Limits::NONE
                    .min_width(372.0)
                    .max_width(372.0)
                    .min_height(1.0)
                    .max_height(1000.0),
            )
            .into()
    }

    fn style(&self) -> Option<cosmic::iced::theme::Style> {
        Some(cosmic::applet::style())
    }
}

fn app_grid_tile<'a>(app: &'a AppEntry, idx: usize) -> Element<'a, Message> {
    let icon_badge = container(icon::from_name(app.icon.as_str()).size(30))
        .width(Length::Fixed(52.0))
        .height(Length::Fixed(52.0))
        .center_x(Length::Fixed(52.0))
        .center_y(Length::Fixed(52.0))
        .style(|_| container::Style {
            background: Some(BADGE_BG.into()),
            border: Border {
                radius: 26.0.into(),
                width: 1.2,
                color: Color::from_rgba(0.216, 0.780, 0.788, 0.42),
            },
            ..Default::default()
        });

    let tile_content = column![
        icon_badge,
        text(app.short_name.as_str())
            .size(11)
            .class(theme::Text::Color(Color::from_rgba(0.92, 0.96, 0.98, 0.92)))
            .center(),
    ]
    .spacing(5)
    .align_x(Alignment::Center)
    .width(Length::Fixed(76.0));

    let mk_tile_style = |bg: Option<Color>| widget::button::Style {
        background: bg.map(Into::into),
        text_color: Some(Color::WHITE),
        border_radius: Radius::from(10.0),
        ..widget::button::Style::new()
    };

    button::custom(tile_content)
        .on_press(Message::LaunchIndex(idx))
        .padding([3, 0])
        .class(theme::Button::Custom {
            active: Box::new(move |_, _| mk_tile_style(None)),
            disabled: Box::new(move |_| mk_tile_style(None)),
            hovered: Box::new(move |_, _| {
                mk_tile_style(Some(Color::from_rgba(0.216, 0.780, 0.788, 0.14)))
            }),
            pressed: Box::new(move |_, _| {
                mk_tile_style(Some(Color::from_rgba(0.216, 0.780, 0.788, 0.24)))
            }),
        })
        .into()
}

fn search_input_style() -> theme::TextInput {
    let mk = |border_color: Color| widget::text_input::Appearance {
        background: Color::from_rgba(0.05, 0.07, 0.095, 0.92).into(),
        border_radius: Radius::from(999.0),
        border_offset: None,
        border_width: 1.5,
        border_color,
        label_color: Color::WHITE,
        placeholder_color: Color::from_rgba(0.75, 0.84, 0.88, 0.68),
        selected_text_color: Color::from_rgb8(0x09, 0x0E, 0x12),
        icon_color: Some(CYAN),
        text_color: Some(Color::WHITE),
        selected_fill: CYAN,
    };

    let border_idle = Color::from_rgba(0.216, 0.780, 0.788, 0.55);
    let border_error = Color::from_rgb8(0xFF, 0x45, 0x3A);

    theme::TextInput::Custom {
        active: Box::new(move |_| mk(border_idle)),
        error: Box::new(move |_| mk(border_error)),
        hovered: Box::new(move |_| mk(CYAN)),
        focused: Box::new(move |_| mk(CYAN)),
        disabled: Box::new(move |_| mk(border_idle)),
    }
}
