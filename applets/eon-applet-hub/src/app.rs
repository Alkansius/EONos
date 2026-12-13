use std::time::Duration;

use cosmic::applet::column as applet_column;
use cosmic::iced::platform_specific::shell::wayland::commands::popup::{destroy_popup, get_popup};
use cosmic::iced::widget::{column, container, mouse_area, row, slider, stack};
use cosmic::iced::{Alignment, Border, Color, Length, Limits, Padding, Subscription, window};
use cosmic::iced::border::Radius;
use cosmic::prelude::*;
use cosmic::theme;
use cosmic::widget::{self, Canvas, Id, button, icon, scrollable, space, text, toggler};

use crate::ring::TelemetryRing;
use crate::telemetry::{self, NetKind, PowerCmd, TelemetrySnapshot};

const CYAN: Color = Color::from_rgb(0.216, 0.780, 0.788);
const CARD_BG: Color = Color::from_rgba(0.11, 0.125, 0.145, 0.90);
const PANEL_BTN_BG: Color = Color::from_rgba(0.08, 0.09, 0.105, 0.92);

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum HubTab {
    #[default]
    ControlCenter,
    Notifications,
}

pub struct EonHub {
    core: cosmic::Core,
    popup: Option<window::Id>,
    popup_autosize_id: Id,
    snapshot: TelemetrySnapshot,
    active_tab: HubTab,
    layout_index: usize,
    is_uk: bool,
}

impl Default for EonHub {
    fn default() -> Self {
        Self {
            core: cosmic::Core::default(),
            popup: None,
            popup_autosize_id: Id::new("eon-hub-popup-autosize"),
            snapshot: TelemetrySnapshot::default(),
            active_tab: HubTab::ControlCenter,
            layout_index: 0,
            is_uk: telemetry::is_ukrainian_locale(),
        }
    }
}

#[derive(Debug, Clone)]
pub enum Message {
    Tick,
    SnapshotLoaded(TelemetrySnapshot),
    TogglePopup,
    ClosePopup,
    PopupClosed(window::Id),
    SelectTab(HubTab),
    CycleLayout,
    SetVolume(f32),
    ToggleMute,
    SetBrightness(f32),
    ToggleWifi(bool),
    ToggleBluetooth(bool),
    ToggleSound(bool),
    OpenSettings(&'static str),
    Power(PowerCmd),
}

impl cosmic::Application for EonHub {
    type Executor = cosmic::executor::Default;
    type Flags = ();
    type Message = Message;

    const APP_ID: &'static str = "org.eonos.AppletHub";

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
        let app = Self {
            core,
            ..Default::default()
        };
        let layout_idx = app.layout_index;
        let load = Task::perform(telemetry::collect_snapshot(layout_idx), |s| {
            cosmic::action::app(Message::SnapshotLoaded(s))
        });
        (app, load)
    }

    fn on_close_requested(&self, id: window::Id) -> Option<Self::Message> {
        Some(Message::PopupClosed(id))
    }

    fn subscription(&self) -> Subscription<Self::Message> {
        cosmic::iced::time::every(Duration::from_secs(2)).map(|_| Message::Tick)
    }

    fn update(&mut self, message: Self::Message) -> Task<cosmic::Action<Self::Message>> {
        match message {
            Message::Tick => {
                let idx = self.layout_index;
                return Task::perform(telemetry::collect_snapshot(idx), |s| {
                    cosmic::action::app(Message::SnapshotLoaded(s))
                });
            }
            Message::SnapshotLoaded(snap) => {
                self.snapshot = snap;
            }
            Message::TogglePopup => {
                return if let Some(id) = self.popup.take() {
                    destroy_popup(id)
                } else {
                    let Some(main_id) = self.core.main_window_id() else {
                        return Task::none();
                    };
                    let new_id = window::Id::unique();
                    self.popup.replace(new_id);
                    let mut popup_settings =
                        self.core
                            .applet
                            .get_popup_settings(main_id, new_id, None, None, None);
                    popup_settings.positioner.size_limits = Limits::NONE
                        .min_width(364.0)
                        .max_width(364.0)
                        .min_height(320.0)
                        .max_height(980.0);
                    get_popup(popup_settings)
                };
            }
            Message::ClosePopup => {
                if let Some(id) = self.popup.take() {
                    return destroy_popup(id);
                }
            }
            Message::PopupClosed(id) => {
                if self.popup.as_ref() == Some(&id) {
                    self.popup = None;
                }
            }
            Message::SelectTab(tab) => {
                self.active_tab = tab;
            }
            Message::CycleLayout => {
                telemetry::switch_input_source();
                let count = self.snapshot.layouts.len().max(1);
                self.layout_index = (self.layout_index + 1) % count;
                self.snapshot.layout_index = self.layout_index;
            }
            Message::SetVolume(val) => {
                self.snapshot.volume_pct = val.clamp(0.0, 1.0);
                self.snapshot.muted = val <= 0.005;
                telemetry::apply_volume(self.snapshot.volume_pct);
            }
            Message::ToggleMute => {
                self.snapshot.muted = !self.snapshot.muted;
                telemetry::toggle_audio_mute();
            }
            Message::SetBrightness(val) => {
                self.snapshot.brightness_pct = val.clamp(0.05, 1.0);
                telemetry::apply_brightness(
                    self.snapshot.brightness_pct,
                    self.snapshot.backlight_name.as_deref(),
                    self.snapshot.backlight_max,
                );
            }
            Message::ToggleWifi(on) => {
                self.snapshot.wifi_enabled = on;
                telemetry::toggle_wifi(on);
            }
            Message::ToggleBluetooth(on) => {
                self.snapshot.bt_enabled = on;
                telemetry::toggle_bluetooth(on);
            }
            Message::ToggleSound(on) => {
                if self.snapshot.muted == on {
                    self.snapshot.muted = !on;
                    telemetry::toggle_audio_mute();
                }
            }
            Message::OpenSettings(page) => {
                telemetry::open_settings_page(page);
                if let Some(id) = self.popup.take() {
                    return destroy_popup(id);
                }
            }
            Message::Power(cmd) => {
                let close_task = if let Some(id) = self.popup.take() {
                    destroy_popup(id)
                } else {
                    Task::none()
                };
                telemetry::run_power_cmd(cmd);
                return close_task;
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

        let content: Element<'_, Message> = if self.popup.is_some() && !in_overflow {
            // Morph top hub widget into Power / Reboot / Lock controls while drawer is open.
            let pwr_btn = circle_action_button("system-shutdown-symbolic", true, Message::Power(PowerCmd::Shutdown));
            let rbt_btn = circle_action_button("system-reboot-symbolic", false, Message::Power(PowerCmd::Reboot));
            let lck_btn = circle_action_button("system-lock-screen-symbolic", false, Message::Power(PowerCmd::Lock));
            let close_trigger = mouse_area(
                applet_column::Column::with_children([pwr_btn, rbt_btn, lck_btn])
                    .spacing(6)
                    .align_x(Alignment::Center)
                    .padding(Padding {
                        top: 8.0,
                        right: 2.0,
                        bottom: 4.0,
                        left: 2.0,
                    }),
            )
            .on_right_press(Message::ClosePopup);
            close_trigger.into()
        } else {
            let side = if in_overflow { 34.0 } else { 44.0 };
            let ring_canvas = Canvas::new(TelemetryRing {
                snapshot: self.snapshot.clone(),
            })
            .width(Length::Fixed(side))
            .height(Length::Fixed(side));

            let labels = container(
                column![
                    text(&self.snapshot.time_str)
                        .size(if in_overflow { 9 } else { 10 })
                        .class(theme::Text::Color(Color::WHITE)),
                    text(self.snapshot.current_layout())
                        .size(if in_overflow { 7 } else { 8 })
                        .class(theme::Text::Color(Color::from_rgba(0.84, 0.92, 0.94, 0.85))),
                ]
                .align_x(Alignment::Center)
                .spacing(0),
            )
            .width(Length::Fixed(side))
            .height(Length::Fixed(side))
            .center_x(Length::Fixed(side))
            .center_y(Length::Fixed(side));

            let ring_badge = stack([ring_canvas.into(), labels.into()]);
            let ring_btn = button::custom(ring_badge)
                .on_press(Message::TogglePopup)
                .padding(2)
                .class(theme::Button::AppletIcon);
            if in_overflow {
                ring_btn.into()
            } else {
                container(ring_btn)
                    .padding(Padding {
                        top: 8.0,
                        right: 0.0,
                        bottom: 4.0,
                        left: 0.0,
                    })
                    .into()
            }
        };

        if in_overflow {
            content
        } else {
            self.core.applet.autosize_window(content).into()
        }
    }

    fn view_window(&self, _id: window::Id) -> Element<'_, Self::Message> {
        let net_icon = match self.snapshot.net_kind {
            NetKind::Wifi(4) => "network-wireless-signal-excellent-symbolic",
            NetKind::Wifi(3) => "network-wireless-signal-good-symbolic",
            NetKind::Wifi(2) => "network-wireless-signal-ok-symbolic",
            NetKind::Wifi(_) => "network-wireless-signal-weak-symbolic",
            NetKind::Ethernet => "network-wired-symbolic",
            NetKind::Offline => "network-wireless-offline-symbolic",
        };
        let bt_icon = if self.snapshot.bt_enabled {
            "bluetooth-active-symbolic"
        } else {
            "bluetooth-disabled-symbolic"
        };
        let sound_icon = if self.snapshot.muted || self.snapshot.volume_pct < 0.01 {
            "audio-volume-muted-symbolic"
        } else if self.snapshot.volume_pct < 0.5 {
            "audio-volume-medium-symbolic"
        } else {
            "audio-volume-high-symbolic"
        };
        let bat_label = match self.snapshot.battery_pct {
            Some(pct) => format!("{pct}%"),
            None => "AC".to_owned(),
        };

        // Top compact status header card
        let status_header = styled_card(
            row![
                text(&self.snapshot.time_str)
                    .size(16)
                    .class(theme::Text::Color(Color::WHITE)),
                text(&self.snapshot.date_str)
                    .size(11)
                    .class(theme::Text::Color(Color::from_rgba(0.80, 0.85, 0.88, 0.78))),
                space::horizontal(),
                button::custom(
                    text(self.snapshot.current_layout())
                        .size(11)
                        .class(theme::Text::Color(CYAN))
                )
                .on_press(Message::CycleLayout)
                .padding([2, 6])
                .class(pill_button_class(false)),
                icon::from_name(net_icon).symbolic(true).size(15),
                icon::from_name(bt_icon).symbolic(true).size(15),
                icon::from_name(sound_icon).symbolic(true).size(15),
                text(bat_label)
                    .size(11)
                    .class(theme::Text::Color(Color::from_rgb8(0x4C, 0xD9, 0x64))),
            ]
            .spacing(7)
            .align_y(Alignment::Center),
            [8, 12],
        );

        // Tabs + Brightness & Volume Sliders card
        let cc_label = if self.is_uk {
            "Центр керування"
        } else {
            "Control center"
        };
        let notif_label = if self.is_uk {
            "Сповіщення"
        } else {
            "Notifications"
        };

        let tabs = row![
            button::custom(text(cc_label).size(12).center().width(Length::Fill))
                .on_press(Message::SelectTab(HubTab::ControlCenter))
                .width(Length::FillPortion(1))
                .padding([6, 8])
                .class(pill_button_class(self.active_tab == HubTab::ControlCenter)),
            button::custom(text(notif_label).size(12).center().width(Length::Fill))
                .on_press(Message::SelectTab(HubTab::Notifications))
                .width(Length::FillPortion(1))
                .padding([6, 8])
                .class(pill_button_class(self.active_tab == HubTab::Notifications)),
        ]
        .spacing(8);

        let brightness_row = row![
            slider(
                0.05..=1.0,
                self.snapshot.brightness_pct,
                Message::SetBrightness
            )
            .step(0.02_f32)
            .width(Length::Fill),
            round_icon_badge("display-brightness-symbolic", Message::OpenSettings("display")),
        ]
        .spacing(10)
        .align_y(Alignment::Center);

        let volume_row = row![
            slider(
                0.0..=1.0,
                if self.snapshot.muted {
                    0.0
                } else {
                    self.snapshot.volume_pct
                },
                Message::SetVolume
            )
            .step(0.02_f32)
            .width(Length::Fill),
            round_icon_badge(sound_icon, Message::ToggleMute),
        ]
        .spacing(10)
        .align_y(Alignment::Center);

        let controls_card = styled_card(
            column![tabs, brightness_row, volume_row].spacing(10),
            [10, 12],
        );

        // Lower section: Control Center Settings or Notifications empty/panel card
        let body_card: Element<'_, Message> = match self.active_tab {
            HubTab::ControlCenter => {
                let settings_title = if self.is_uk {
                    "Налаштування"
                } else {
                    "Settings"
                };

                let rows = column![
                    container(text(settings_title).size(14).class(theme::Text::Color(Color::WHITE)))
                        .center_x(Length::Fill)
                        .padding([2, 0]),
                    settings_toggle_row(
                        "network-wireless-symbolic",
                        if self.is_uk { "Інтернет" } else { "Internet" },
                        "network",
                        self.snapshot.wifi_enabled,
                        Message::ToggleWifi,
                    ),
                    settings_toggle_row(
                        "bluetooth-symbolic",
                        if self.is_uk { "З'єднання" } else { "Connect" },
                        "bluetooth",
                        self.snapshot.bt_enabled,
                        Message::ToggleBluetooth,
                    ),
                    settings_toggle_row(
                        "audio-speakers-symbolic",
                        if self.is_uk { "Звук" } else { "Sounds" },
                        "sound",
                        !self.snapshot.muted,
                        Message::ToggleSound,
                    ),
                    settings_nav_row(
                        "video-display-symbolic",
                        if self.is_uk { "Дисплей" } else { "Display" },
                        "display",
                    ),
                    settings_nav_row(
                        "view-app-grid-symbolic",
                        if self.is_uk { "Програми" } else { "Applications" },
                        "applications",
                    ),
                    settings_nav_row(
                        "battery-full-symbolic",
                        if self.is_uk { "Батарея" } else { "Battery" },
                        "power",
                    ),
                    settings_nav_row(
                        "system-users-symbolic",
                        if self.is_uk { "Акаунти" } else { "Accounts" },
                        "users",
                    ),
                    settings_nav_row(
                        "preferences-desktop-locale-symbolic",
                        if self.is_uk { "Мова" } else { "Language" },
                        "region-language",
                    ),
                    settings_nav_row(
                        "preferences-system-time-symbolic",
                        if self.is_uk { "Час і дата" } else { "Time & date" },
                        "time",
                    ),
                    settings_nav_row(
                        "emblem-system-symbolic",
                        if self.is_uk { "Система" } else { "System" },
                        "system",
                    ),
                    settings_nav_row(
                        "dialog-information-symbolic",
                        if self.is_uk { "Про систему" } else { "About" },
                        "about",
                    ),
                ]
                .spacing(2);

                styled_card(scrollable::vertical(rows).height(Length::Shrink), [10, 10])
            }
            HubTab::Notifications => {
                let empty_msg = if self.is_uk {
                    "Поки що порожньо..."
                } else {
                    "Here is empty..."
                };
                let open_notif_lbl = if self.is_uk {
                    "Налаштування сповіщень"
                } else {
                    "Notification settings"
                };
                let inner = column![
                    container(text(notif_label).size(14).class(theme::Text::Color(Color::WHITE)))
                        .center_x(Length::Fill),
                    container(
                        text(empty_msg)
                            .size(13)
                            .class(theme::Text::Color(Color::from_rgba(0.85, 0.89, 0.92, 0.65)))
                    )
                    .center_x(Length::Fill)
                    .center_y(Length::Fixed(180.0)),
                    button::custom(text(open_notif_lbl).size(12).center().width(Length::Fill))
                        .on_press(Message::OpenSettings("notifications"))
                        .width(Length::Fill)
                        .padding([6, 10])
                        .class(pill_button_class(false)),
                ]
                .spacing(10);
                styled_card(inner, [12, 12])
            }
        };

        let root = column![status_header, controls_card, body_card]
            .spacing(8)
            .padding(10)
            .width(Length::Fixed(348.0));

        let hub_card = container(root).style(|_| container::Style {
            background: Some(Color::from_rgba(0.04, 0.055, 0.075, 0.88).into()),
            text_color: Some(Color::WHITE),
            icon_color: Some(Color::WHITE),
            border: Border {
                radius: 14.0.into(),
                width: 1.0,
                color: Color::from_rgba(0.216, 0.780, 0.788, 0.28),
            },
            ..Default::default()
        });

        let framed = container(hub_card)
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
                    .min_width(364.0)
                    .max_width(364.0)
                    .min_height(1.0)
                    .max_height(1000.0),
            )
            .into()
    }

    fn style(&self) -> Option<cosmic::iced::theme::Style> {
        Some(cosmic::applet::style())
    }
}

fn circle_action_button<'a>(
    icon_name: &'static str,
    highlight_ring: bool,
    msg: Message,
) -> Element<'a, Message> {
    let icon_w = icon::from_name(icon_name).symbolic(true).size(18);
    let badge = container(icon_w)
        .width(Length::Fixed(38.0))
        .height(Length::Fixed(38.0))
        .center_x(Length::Fixed(38.0))
        .center_y(Length::Fixed(38.0))
        .style(move |_| container::Style {
            background: Some(PANEL_BTN_BG.into()),
            icon_color: Some(if highlight_ring { CYAN } else { Color::WHITE }),
            border: Border {
                radius: 19.0.into(),
                width: if highlight_ring { 2.0 } else { 1.0 },
                color: if highlight_ring {
                    CYAN
                } else {
                    Color::from_rgba(0.22, 0.45, 0.48, 0.55)
                },
            },
            ..Default::default()
        });

    button::custom(badge)
        .on_press(msg)
        .padding(0)
        .class(theme::Button::AppletIcon)
        .into()
}

fn round_icon_badge<'a>(icon_name: &'static str, msg: Message) -> Element<'a, Message> {
    let circle = container(icon::from_name(icon_name).symbolic(true).size(14))
        .width(Length::Fixed(28.0))
        .height(Length::Fixed(28.0))
        .center_x(Length::Fixed(28.0))
        .center_y(Length::Fixed(28.0))
        .style(|_| container::Style {
            background: Some(Color::from_rgba(0.16, 0.36, 0.38, 0.55).into()),
            icon_color: Some(Color::WHITE),
            border: Border {
                radius: 14.0.into(),
                width: 1.0,
                color: Color::from_rgba(0.216, 0.780, 0.788, 0.65),
            },
            ..Default::default()
        });

    button::custom(circle)
        .on_press(msg)
        .padding(0)
        .class(theme::Button::AppletIcon)
        .into()
}

fn settings_nav_row<'a>(
    icon_name: &'static str,
    label: &'static str,
    page: &'static str,
) -> Element<'a, Message> {
    let inner = row![
        icon::from_name(icon_name).symbolic(true).size(16),
        text(label).size(13).width(Length::Fill),
        icon::from_name("go-next-symbolic").symbolic(true).size(14),
    ]
    .spacing(10)
    .align_y(Alignment::Center)
    .padding([6, 8]);

    button::custom(inner)
        .on_press(Message::OpenSettings(page))
        .width(Length::Fill)
        .class(theme::Button::MenuItem)
        .into()
}

fn settings_toggle_row<'a>(
    icon_name: &'static str,
    label: &'static str,
    page: &'static str,
    state: bool,
    on_toggle: impl Fn(bool) -> Message + 'static,
) -> Element<'a, Message> {
    let nav = button::custom(
        row![
            icon::from_name(icon_name).symbolic(true).size(16),
            text(label).size(13).width(Length::Fill),
            icon::from_name("go-next-symbolic").symbolic(true).size(14),
        ]
        .spacing(10)
        .align_y(Alignment::Center)
        .padding([6, 8]),
    )
    .on_press(Message::OpenSettings(page))
    .width(Length::Fill)
    .class(theme::Button::MenuItem);

    row![
        nav,
        toggler(state).on_toggle(on_toggle).size(20.0),
    ]
    .spacing(8)
    .align_y(Alignment::Center)
    .padding([0, 4])
    .into()
}

fn styled_card<'a>(
    content: impl Into<Element<'a, Message>>,
    pad: [u16; 2],
) -> Element<'a, Message> {
    container(content)
        .padding([pad[0], pad[1]])
        .width(Length::Fill)
        .style(|_| container::Style {
            background: Some(CARD_BG.into()),
            text_color: Some(Color::WHITE),
            icon_color: Some(Color::WHITE),
            border: Border {
                radius: 12.0.into(),
                width: 1.0,
                color: Color::from_rgba(0.216, 0.780, 0.788, 0.30),
            },
            ..Default::default()
        })
        .into()
}

fn pill_button_class(active: bool) -> theme::Button {
    let mk_style = move |hovered: bool, pressed: bool| {
        let alpha = if active {
            if pressed { 0.92 } else if hovered { 0.85 } else { 0.72 }
        } else if pressed {
            0.90
        } else if hovered {
            0.80
        } else {
            0.60
        };
        let bg = if active {
            Color::from_rgba(0.216, 0.62, 0.65, alpha)
        } else {
            Color::from_rgba(0.08, 0.10, 0.12, alpha)
        };
        widget::button::Style {
            background: Some(bg.into()),
            text_color: Some(Color::WHITE),
            border_radius: Radius::from(999.0),
            border_width: 1.0,
            border_color: if active {
                CYAN
            } else {
                Color::from_rgba(0.216, 0.780, 0.788, 0.45)
            },
            ..widget::button::Style::new()
        }
    };

    theme::Button::Custom {
        active: Box::new(move |_, _| mk_style(false, false)),
        disabled: Box::new(move |_| mk_style(false, false)),
        hovered: Box::new(move |_, _| mk_style(true, false)),
        pressed: Box::new(move |_, _| mk_style(true, true)),
    }
}
