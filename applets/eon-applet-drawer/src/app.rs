use std::time::Duration;

use cosmic::iced::border::Radius;
use cosmic::iced::clipboard;
use cosmic::iced::event;
use cosmic::iced::keyboard::{self, Key, key::Named};
use cosmic::iced::platform_specific::shell::wayland::commands::popup::{destroy_popup, get_popup};
use cosmic::iced::time::Instant;
use cosmic::iced::widget::{column, container, mouse_area, row};
use cosmic::iced::{Alignment, Border, Color, Length, Limits, Padding, Subscription, window};
use cosmic::prelude::*;
use cosmic::theme;
use cosmic::widget::{self, Id, button, icon, scrollable, space, text};

use crate::calc::{self, CalcResult};
use crate::desktop::{self, AppEntry};

const CYAN: Color = Color::from_rgb(0.216, 0.780, 0.788);
const BTN_BG: Color = Color::from_rgba(0.227, 0.227, 0.227, 0.60);
const BTN_RING: Color = Color::from_rgba(0.420, 0.753, 0.773, 0.56);
const BTN_RING_ACTIVE: Color = Color::from_rgba(0.420, 0.753, 0.773, 0.82);
const BTN_BAR_IDLE: Color = Color::from_rgba(0.855, 0.902, 0.914, 0.98);
const BTN_BAR_ACTIVE: Color = Color::from_rgb(0.243, 0.765, 0.894);
const DRAWER_OPEN_MS: f32 = 220.0;
const DRAWER_CLOSE_MS: f32 = 140.0;

#[derive(Debug, Clone, Copy)]
struct DrawerAnim {
    from: f32,
    to: f32,
    started_at: Instant,
    duration: Duration,
}

pub struct EonDrawer {
    core: cosmic::Core,
    popup: Option<window::Id>,
    apps: Vec<AppEntry>,
    query: String,
    calc_copied: bool,
    search_id: Id,
    popup_autosize_id: Id,
    btn_hovered: bool,
    is_uk: bool,
    popup_anim_val: f32,
    popup_anim: Option<DrawerAnim>,
    closing_popup: bool,
}

impl Default for EonDrawer {
    fn default() -> Self {
        Self {
            core: cosmic::Core::default(),
            popup: None,
            apps: desktop::load_applications(),
            query: String::new(),
            calc_copied: false,
            search_id: Id::new("eon-drawer-search"),
            popup_autosize_id: Id::new("eon-drawer-popup-autosize"),
            btn_hovered: false,
            is_uk: desktop::is_ukrainian_locale(),
            popup_anim_val: 0.0,
            popup_anim: None,
            closing_popup: false,
        }
    }
}

#[derive(Debug, Clone)]
pub enum Message {
    TogglePopup,
    BtnHovered(bool),
    AnimateTick(Instant),
    PopupClosed(window::Id),
    FocusSearch(window::Id),
    EscapePressed,
    QueryChanged(String),
    ClearQuery,
    CopyCalc(String),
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

    fn subscription(&self) -> Subscription<Self::Message> {
        let mut subs = Vec::new();
        if self.popup_anim.is_some() {
            subs.push(
                cosmic::iced::time::every(Duration::from_millis(16)).map(Message::AnimateTick),
            );
        }
        if self.popup.is_some() {
            subs.push(event::listen_with(|evt, _status, id| match evt {
                cosmic::iced::Event::Window(
                    window::Event::Opened { .. } | window::Event::Focused,
                ) => Some(Message::FocusSearch(id)),
                cosmic::iced::Event::Keyboard(keyboard::Event::KeyReleased {
                    key: Key::Named(Named::Escape),
                    ..
                }) => Some(Message::EscapePressed),
                _ => None,
            }));
        }
        Subscription::batch(subs)
    }

    fn update(&mut self, message: Self::Message) -> Task<cosmic::Action<Self::Message>> {
        match message {
            Message::TogglePopup => {
                if self.popup.is_some() && !self.closing_popup {
                    self.start_popup_close(Instant::now());
                    return Task::none();
                }
                if self.popup.is_some() && self.closing_popup {
                    self.start_popup_open(Instant::now());
                    return Task::none();
                }
                let Some(main_id) = self.core.main_window_id() else {
                    return Task::none();
                };
                self.apps = desktop::load_applications();
                self.query.clear();
                self.calc_copied = false;

                let new_id = window::Id::unique();
                self.popup.replace(new_id);
                self.popup_anim_val = 0.0;
                self.start_popup_open(Instant::now());
                let mut popup_settings =
                    self.core
                        .applet
                        .get_popup_settings(main_id, new_id, None, None, None);
                popup_settings.grab = true;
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
            Message::BtnHovered(hovered) => {
                self.btn_hovered = hovered;
            }
            Message::AnimateTick(now) => {
                if let Some(id) = self.step_popup_anim(now) {
                    self.query.clear();
                    self.calc_copied = false;
                    return destroy_popup(id);
                }
            }
            Message::PopupClosed(id) => {
                if self.popup.as_ref() == Some(&id) {
                    self.popup = None;
                    self.popup_anim = None;
                    self.popup_anim_val = 0.0;
                    self.closing_popup = false;
                    self.query.clear();
                    self.calc_copied = false;
                }
            }
            Message::FocusSearch(id) => {
                if self.popup == Some(id) && !self.closing_popup {
                    return widget::text_input::focus(self.search_id.clone());
                }
            }
            Message::EscapePressed => {
                if !self.query.is_empty() {
                    self.query.clear();
                    self.calc_copied = false;
                    return widget::text_input::focus(self.search_id.clone());
                }
                if self.popup.is_some() && !self.closing_popup {
                    self.start_popup_close(Instant::now());
                }
            }
            Message::QueryChanged(q) => {
                self.query = q;
                self.calc_copied = false;
            }
            Message::ClearQuery => {
                self.query.clear();
                self.calc_copied = false;
                return widget::text_input::focus(self.search_id.clone());
            }
            Message::CopyCalc(val) => {
                self.calc_copied = true;
                return clipboard::write(val);
            }
            Message::LaunchIndex(idx) => {
                let filtered = desktop::filter_and_rank(&self.apps, &self.query);
                if let Some(app) = filtered.get(idx) {
                    desktop::launch_app(app);
                    self.query.clear();
                    self.calc_copied = false;
                    if let Some(id) = self.popup.take() {
                        self.popup_anim = None;
                        self.popup_anim_val = 0.0;
                        self.closing_popup = false;
                        return destroy_popup(id);
                    }
                }
            }
            Message::LaunchFirst => {
                let filtered = desktop::filter_and_rank(&self.apps, &self.query);
                if filtered.is_empty()
                    && let Some(calc_res) = calc::evaluate(&self.query)
                {
                    self.calc_copied = true;
                    return clipboard::write(calc_res.formatted);
                }
                if let Some(app) = filtered.first() {
                    desktop::launch_app(app);
                    self.query.clear();
                    self.calc_copied = false;
                    if let Some(id) = self.popup.take() {
                        self.popup_anim = None;
                        self.popup_anim_val = 0.0;
                        self.closing_popup = false;
                        return destroy_popup(id);
                    }
                } else if let Some(calc_res) = calc::evaluate(&self.query) {
                    self.calc_copied = true;
                    return clipboard::write(calc_res.formatted);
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

        let icon_side = if in_overflow { 31.0 } else { 44.0 };
        let active_t = if self.btn_hovered {
            1.0_f32
        } else {
            self.popup_anim_val.clamp(0.0, 1.0)
        };
        let badge = drawer_menu_badge(icon_side, active_t);

        let btn = button::custom(
            container(badge)
                .width(Length::Fixed(icon_side + 4.0))
                .height(Length::Fixed(icon_side + 4.0))
                .center_x(Length::Fixed(icon_side + 4.0))
                .center_y(Length::Fixed(icon_side + 4.0)),
        )
        .on_press(Message::TogglePopup)
        .padding(2)
        .class(theme::Button::AppletIcon);

        let interactive = mouse_area(btn)
            .on_enter(Message::BtnHovered(true))
            .on_exit(Message::BtnHovered(false));

        if in_overflow {
            interactive.into()
        } else {
            let padded = container(interactive).padding(Padding {
                top: 4.0,
                right: 0.0,
                bottom: 8.0,
                left: 0.0,
            });
            self.core.applet.autosize_window(padded).into()
        }
    }

    fn view_window(&self, _id: window::Id) -> Element<'_, Self::Message> {
        let p = self.popup_anim_val.clamp(0.0, 1.0);
        let p_header = stagger_progress(p, 0.0, 0.72);
        let p_search = stagger_progress(p, 0.16, 1.0);

        let title = if self.is_uk {
            "Програми"
        } else {
            "Applications"
        };
        let placeholder = if self.is_uk {
            "Пошук програм або 2+2..."
        } else {
            "Search apps or 2+2..."
        };
        let empty_lbl = if self.is_uk {
            "Нічого не знайдено"
        } else {
            "No matching applications"
        };

        let header = container(
            text(title)
                .size(15)
                .class(theme::Text::Color(fade_color(Color::WHITE, p_header))),
        )
        .center_x(Length::Fill)
        .padding([4, 0]);

        let calc_result = calc::evaluate(&self.query);
        let filtered = desktop::filter_and_rank(&self.apps, &self.query);
        let grid_body: Element<'_, Message> = if filtered.is_empty() {
            if calc_result.is_some() {
                space::vertical().height(Length::Fill).into()
            } else {
                container(
                    text(empty_lbl)
                        .size(13)
                        .class(theme::Text::Color(fade_color(
                            Color::from_rgba(0.84, 0.88, 0.90, 0.65),
                            p,
                        ))),
                )
                .width(Length::Fill)
                .height(Length::Fill)
                .center_x(Length::Fill)
                .center_y(Length::Fill)
                .into()
            }
        } else {
            let row_spacing = 12.0 + (1.0 - p) * 6.0;
            let mut rows_col = column![].spacing(row_spacing).padding([4, 4]);
            for (row_idx, chunk) in filtered.chunks(4).enumerate() {
                let start = (row_idx.min(5) as f32) * 0.045;
                let row_alpha = stagger_progress(p, start, (start + 0.72).min(1.0));
                let mut r = row![].spacing(8).align_y(Alignment::Start);
                for (col_idx, app) in chunk.iter().enumerate() {
                    let flat_idx = row_idx * 4 + col_idx;
                    r = r.push(app_grid_tile(app, flat_idx, row_alpha));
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
            .always_active()
            .on_input(Message::QueryChanged)
            .on_clear(Message::ClearQuery)
            .on_submit(|_| Message::LaunchFirst)
            .style(search_input_style(p_search))
            .size(13)
            .width(Length::Fill);

        let mut root_col = column![header].spacing(10);
        if let Some(res) = calc_result {
            root_col = root_col.push(calc_result_card(res, self.calc_copied, self.is_uk, p));
        }
        let root = root_col
            .push(grid_body)
            .push(search_field)
            .padding([12, 10])
            .width(Length::Fixed(356.0))
            .height(Length::Fixed(640.0));

        let panel_card = container(root).style(move |_| container::Style {
            background: Some(fade_color(Color::from_rgba(0.04, 0.055, 0.075, 0.92), p).into()),
            text_color: Some(fade_color(Color::WHITE, p)),
            icon_color: Some(fade_color(Color::WHITE, p)),
            border: Border {
                radius: 14.0.into(),
                width: 1.0,
                color: fade_color(Color::from_rgba(0.216, 0.780, 0.788, 0.30), p),
            },
            ..Default::default()
        });

        let slide_x = (1.0 - p) * 6.0;
        let slide_y = (1.0 - p) * 16.0;
        let framed = container(panel_card)
            .padding(Padding {
                top: 10.0 + slide_y,
                right: 10.0 + slide_x,
                bottom: (10.0 - slide_y * 0.45).max(2.0),
                left: (6.0 - slide_x).max(0.0),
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

fn drawer_menu_badge<'a>(side: f32, active_t: f32) -> Element<'a, Message> {
    let t = active_t.clamp(0.0, 1.0);
    let bar_w = side * (40.0 / 72.0);
    let bar_h = side * (10.5 / 72.0);
    let bar_gap = side * (4.0 / 72.0);
    let bar_radius = (side * (0.8 / 72.0)).max(0.5);
    let border_w = (side * (2.0 / 72.0)).max(1.2);
    let bar_color = lerp_color(BTN_BAR_IDLE, BTN_BAR_ACTIVE, t);
    let ring_color = lerp_color(BTN_RING, BTN_RING_ACTIVE, t);

    let mk_bar = move || {
        container(space::horizontal())
            .width(Length::Fixed(bar_w))
            .height(Length::Fixed(bar_h))
            .style(move |_| container::Style {
                background: Some(bar_color.into()),
                border: Border {
                    radius: bar_radius.into(),
                    ..Default::default()
                },
                ..Default::default()
            })
    };

    let bars = column![mk_bar(), mk_bar(), mk_bar()]
        .spacing(bar_gap)
        .align_x(Alignment::Center);

    container(bars)
        .width(Length::Fixed(side))
        .height(Length::Fixed(side))
        .center_x(Length::Fixed(side))
        .center_y(Length::Fixed(side))
        .style(move |_| container::Style {
            background: Some(BTN_BG.into()),
            border: Border {
                radius: (side * 0.5).into(),
                width: border_w,
                color: ring_color,
            },
            ..Default::default()
        })
        .into()
}

fn lerp_color(a: Color, b: Color, t: f32) -> Color {
    let k = t.clamp(0.0, 1.0);
    Color::from_rgba(
        a.r + (b.r - a.r) * k,
        a.g + (b.g - a.g) * k,
        a.b + (b.b - a.b) * k,
        a.a + (b.a - a.a) * k,
    )
}

fn calc_result_card<'a>(
    res: CalcResult,
    copied: bool,
    is_uk: bool,
    alpha: f32,
) -> Element<'a, Message> {
    let tag = if is_uk { "Калькулятор" } else { "Calculator" };
    let action_lbl = if copied {
        if is_uk { "Скопійовано ✓" } else { "Copied ✓" }
    } else if is_uk {
        "Копіювати"
    } else {
        "Copy"
    };

    let copy_val = res.formatted.clone();
    let header_line = format!("{tag} · {}", res.expression);
    let result_line = format!("= {}", res.formatted);

    let left_col = column![
        text(header_line)
            .size(11)
            .class(theme::Text::Color(fade_color(
                Color::from_rgba(0.76, 0.90, 0.94, 0.78),
                alpha,
            ))),
        text(result_line)
            .size(22)
            .class(theme::Text::Color(fade_color(Color::WHITE, alpha))),
    ]
    .spacing(2)
    .width(Length::Fill);

    let copy_pill = container(
        text(action_lbl)
            .size(11)
            .class(theme::Text::Color(fade_color(
                if copied {
                    Color::from_rgb(0.42, 0.96, 0.78)
                } else {
                    CYAN
                },
                alpha,
            ))),
    )
    .padding([5, 10])
    .style(move |_| container::Style {
        background: Some(fade_color(Color::from_rgba(0.216, 0.780, 0.788, 0.16), alpha).into()),
        border: Border {
            radius: 999.0.into(),
            width: 1.0,
            color: fade_color(Color::from_rgba(0.216, 0.780, 0.788, 0.45), alpha),
        },
        ..Default::default()
    });

    let body = row![left_col, copy_pill]
        .spacing(10)
        .align_y(Alignment::Center)
        .width(Length::Fill);

    let mk_style = move |bg: Color, border: Color| widget::button::Style {
        background: Some(fade_color(bg, alpha).into()),
        text_color: Some(fade_color(Color::WHITE, alpha)),
        border_radius: Radius::from(12.0),
        border_width: 1.0,
        border_color: fade_color(border, alpha),
        ..widget::button::Style::new()
    };

    button::custom(body)
        .on_press(Message::CopyCalc(copy_val))
        .padding([10, 12])
        .width(Length::Fill)
        .class(theme::Button::Custom {
            active: Box::new(move |_, _| {
                mk_style(
                    Color::from_rgba(0.08, 0.18, 0.22, 0.78),
                    Color::from_rgba(0.216, 0.780, 0.788, 0.42),
                )
            }),
            disabled: Box::new(move |_| {
                mk_style(
                    Color::from_rgba(0.08, 0.18, 0.22, 0.78),
                    Color::from_rgba(0.216, 0.780, 0.788, 0.42),
                )
            }),
            hovered: Box::new(move |_, _| {
                mk_style(
                    Color::from_rgba(0.11, 0.24, 0.29, 0.88),
                    Color::from_rgba(0.243, 0.765, 0.894, 0.75),
                )
            }),
            pressed: Box::new(move |_, _| {
                mk_style(
                    Color::from_rgba(0.14, 0.29, 0.35, 0.94),
                    CYAN,
                )
            }),
        })
        .into()
}

fn app_grid_tile<'a>(app: &'a AppEntry, idx: usize, alpha: f32) -> Element<'a, Message> {
    let icon_widget: Element<'a, Message> = if let Some(path) = &app.icon_path {
        icon::icon(icon::from_path(path.clone())).size(48).into()
    } else {
        icon::from_name(app.icon.as_str()).size(48).into()
    };

    let icon_badge = container(icon_widget)
        .width(Length::Fixed(56.0))
        .height(Length::Fixed(56.0))
        .center_x(Length::Fixed(56.0))
        .center_y(Length::Fixed(56.0));

    let tile_content = column![
        icon_badge,
        text(app.short_name.as_str())
            .size(11)
            .class(theme::Text::Color(fade_color(
                Color::from_rgba(0.92, 0.96, 0.98, 0.92),
                alpha,
            )))
            .center(),
    ]
    .spacing(5)
    .align_x(Alignment::Center)
    .width(Length::Fixed(76.0));

    let mk_tile_style = move |bg: Option<Color>| widget::button::Style {
        background: bg.map(|c| fade_color(c, alpha).into()),
        text_color: Some(fade_color(Color::WHITE, alpha)),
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

fn search_input_style(alpha: f32) -> theme::TextInput {
    let mk = move |border_color: Color| widget::text_input::Appearance {
        background: fade_color(Color::from_rgba(0.05, 0.07, 0.095, 0.92), alpha).into(),
        border_radius: Radius::from(999.0),
        border_offset: None,
        border_width: 1.5,
        border_color: fade_color(border_color, alpha),
        label_color: fade_color(Color::WHITE, alpha),
        placeholder_color: fade_color(Color::from_rgba(0.75, 0.84, 0.88, 0.68), alpha),
        selected_text_color: Color::from_rgb8(0x09, 0x0E, 0x12),
        icon_color: Some(fade_color(CYAN, alpha)),
        text_color: Some(fade_color(Color::WHITE, alpha)),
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

impl EonDrawer {
    fn start_popup_open(&mut self, now: Instant) {
        self.closing_popup = false;
        let dist = (1.0 - self.popup_anim_val).abs().max(0.15);
        let dur_ms = (DRAWER_OPEN_MS * dist).max(60.0).round() as u64;
        self.popup_anim = Some(DrawerAnim {
            from: self.popup_anim_val,
            to: 1.0,
            started_at: now,
            duration: Duration::from_millis(dur_ms),
        });
    }

    fn start_popup_close(&mut self, now: Instant) {
        self.closing_popup = true;
        let dist = self.popup_anim_val.abs().max(0.15);
        let dur_ms = (DRAWER_CLOSE_MS * dist).max(50.0).round() as u64;
        self.popup_anim = Some(DrawerAnim {
            from: self.popup_anim_val,
            to: 0.0,
            started_at: now,
            duration: Duration::from_millis(dur_ms),
        });
    }

    fn step_popup_anim(&mut self, now: Instant) -> Option<window::Id> {
        let anim = self.popup_anim?;
        let total = anim.duration.as_secs_f32().max(0.001);
        let raw = (now.saturating_duration_since(anim.started_at).as_secs_f32() / total)
            .clamp(0.0, 1.0);
        let eased = if anim.to > anim.from {
            ease_out_cubic(raw)
        } else {
            ease_in_cubic(raw)
        };
        self.popup_anim_val = (anim.from + (anim.to - anim.from) * eased).clamp(0.0, 1.0);
        if raw >= 1.0 {
            self.popup_anim_val = anim.to;
            self.popup_anim = None;
            if self.closing_popup {
                self.closing_popup = false;
                return self.popup.take();
            }
        }
        None
    }
}

fn fade_color(mut color: Color, alpha: f32) -> Color {
    color.a *= alpha.clamp(0.0, 1.0);
    color
}

fn stagger_progress(progress: f32, start: f32, end: f32) -> f32 {
    let span = (end - start).max(0.001);
    ((progress - start) / span).clamp(0.0, 1.0)
}

fn ease_out_cubic(t: f32) -> f32 {
    let x = 1.0 - t.clamp(0.0, 1.0);
    1.0 - x * x * x
}

fn ease_in_cubic(t: f32) -> f32 {
    let x = t.clamp(0.0, 1.0);
    x * x * x
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn animates_drawer_open_and_close_lifecycle() {
        let mut drawer = EonDrawer::default();
        let pid = window::Id::unique();
        drawer.popup = Some(pid);

        let t0 = Instant::now();
        drawer.start_popup_open(t0);
        assert!(!drawer.closing_popup);
        assert!(drawer.step_popup_anim(t0 + Duration::from_millis(90)).is_none());
        assert!(drawer.popup_anim_val > 0.3 && drawer.popup_anim_val < 1.0);
        assert!(drawer.step_popup_anim(t0 + Duration::from_millis(280)).is_none());
        assert_eq!(drawer.popup_anim_val, 1.0);
        assert!(drawer.popup_anim.is_none());

        let t1 = t0 + Duration::from_millis(320);
        drawer.start_popup_close(t1);
        assert!(drawer.closing_popup);
        assert!(drawer.step_popup_anim(t1 + Duration::from_millis(50)).is_none());
        assert_eq!(drawer.step_popup_anim(t1 + Duration::from_millis(200)), Some(pid));
        assert!(drawer.popup.is_none());
        assert!(!drawer.closing_popup);
        assert_eq!(drawer.popup_anim_val, 0.0);
    }
}
