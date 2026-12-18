use std::time::Duration;

use cosmic::applet::column as applet_column;
use cosmic::cctk::cosmic_protocols::keyboard_layout::v1::client::zcosmic_keyboard_layout_v1::ZcosmicKeyboardLayoutV1;
use cosmic::cctk::wayland_client::{Connection, Proxy, backend::Backend};
use cosmic::iced::border::Radius;
use cosmic::iced::event::{
    self, PlatformSpecific,
    wayland::{Event as WaylandEvent, OutputEvent},
};
use cosmic::iced::platform_specific::shell::wayland::commands::popup::{destroy_popup, get_popup};
use cosmic::iced::time::Instant;
use cosmic::iced::widget::{column, container, mouse_area, row, slider, stack};
use cosmic::iced::{Alignment, Border, Color, Length, Limits, Padding, Subscription, window};
use cosmic::prelude::*;
use cosmic::theme;
use cosmic::widget::{self, Canvas, Id, button, icon, scrollable, space, text, toggler};

use crate::notifications::{self, NotificationItem};
use crate::ring::TelemetryRing;
use crate::telemetry::{self, NetKind, PowerCmd, TelemetrySnapshot};
use crate::wayland;

const CYAN: Color = Color::from_rgb(0.216, 0.780, 0.788);
const CARD_BG: Color = Color::from_rgba(0.11, 0.125, 0.145, 0.90);
const PANEL_BTN_BG: Color = Color::from_rgba(0.08, 0.09, 0.105, 0.92);
const INDICATOR_REVEAL_SECS: u64 = 7;
const MORPH_OPEN_MS: f32 = 380.0;
const MORPH_CLOSE_MS: f32 = 480.0;
const POPUP_OPEN_MS: f32 = 210.0;
const POPUP_CLOSE_MS: f32 = 140.0;
const TAB_SWITCH_MS: f32 = 160.0;
const TOP_SLOT_SIZE: f32 = 52.0;
const HUB_OUTER_PAD: Padding = Padding {
    top: 8.0,
    right: 0.0,
    bottom: 4.0,
    left: 0.0,
};

#[derive(Debug, Clone, Copy)]
struct MorphAnim {
    from: f32,
    to: f32,
    started_at: Instant,
    duration: Duration,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum HubTab {
    #[default]
    ControlCenter,
    Notifications,
}

#[derive(Debug, Default)]
pub struct Flags {
    pub wayland_connection: Option<Connection>,
}

pub struct EonHub {
    core: cosmic::Core,
    popup: Option<window::Id>,
    popup_autosize_id: Id,
    snapshot: TelemetrySnapshot,
    active_tab: HubTab,
    layout_index: usize,
    is_uk: bool,
    wayland_connection: Option<Connection>,
    keyboard_layout: Option<ZcosmicKeyboardLayoutV1>,
    ring_morph: f32,
    morph_anim: Option<MorphAnim>,
    popup_anim_val: f32,
    popup_anim: Option<MorphAnim>,
    closing_popup: bool,
    tab_anim_val: f32,
    tab_anim: Option<MorphAnim>,
    indicator_timer_token: u64,
    snapshot_initialized: bool,
    notifications: Vec<NotificationItem>,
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
            wayland_connection: None,
            keyboard_layout: None,
            ring_morph: 0.0,
            morph_anim: None,
            popup_anim_val: 0.0,
            popup_anim: None,
            closing_popup: false,
            tab_anim_val: 1.0,
            tab_anim: None,
            indicator_timer_token: 0,
            snapshot_initialized: false,
            notifications: Vec::new(),
        }
    }
}

#[derive(Debug, Clone)]
pub enum Message {
    Tick,
    SnapshotLoaded(TelemetrySnapshot),
    RingHovered,
    HideIndicators(u64),
    AnimateTick(Instant),
    TogglePopup,
    ClosePopup,
    PopupClosed(window::Id),
    SelectTab(HubTab),
    CycleLayout,
    WaylandConnection(Backend),
    Wayland(wayland::Event),
    SetVolume(f32),
    ToggleMute,
    SetBrightness(f32),
    ToggleWifi(bool),
    ToggleBluetooth(bool),
    ToggleSound(bool),
    OpenSettings(&'static str),
    OpenDisplayMode,
    Power(PowerCmd),
    Notification(notifications::Event),
    DismissNotification(u32),
    ClearNotifications,
}

impl cosmic::Application for EonHub {
    type Executor = cosmic::executor::Default;
    type Flags = Flags;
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
        flags: Self::Flags,
    ) -> (Self, Task<cosmic::Action<Self::Message>>) {
        let app = Self {
            core,
            wayland_connection: flags.wayland_connection,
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
        let mut subscriptions = vec![
            cosmic::iced::time::every(Duration::from_secs(2)).map(|_| Message::Tick),
            notifications::subscription().map(Message::Notification),
        ];
        if let Some(connection) = &self.wayland_connection {
            subscriptions.push(wayland::subscription(connection.clone()).map(Message::Wayland));
        } else {
            subscriptions.push(event::listen_with(|evt, _, _| match evt {
                cosmic::iced::Event::PlatformSpecific(PlatformSpecific::Wayland(
                    WaylandEvent::Output(OutputEvent::Created(_), output),
                )) => output.backend().upgrade().map(Message::WaylandConnection),
                _ => None,
            }));
        }
        if self.morph_anim.is_some() || self.popup_anim.is_some() || self.tab_anim.is_some() {
            subscriptions.push(
                cosmic::iced::time::every(Duration::from_millis(16)).map(Message::AnimateTick),
            );
        }
        Subscription::batch(subscriptions)
    }

    fn update(&mut self, message: Self::Message) -> Task<cosmic::Action<Self::Message>> {
        match message {
            Message::Tick => {
                let idx = self.layout_index;
                return Task::perform(telemetry::collect_snapshot(idx), |s| {
                    cosmic::action::app(Message::SnapshotLoaded(s))
                });
            }
            Message::SnapshotLoaded(mut snap) => {
                let count = snap.layouts.len().max(1);
                self.layout_index %= count;
                snap.layout_index = self.layout_index;
                let reveal = should_reveal_indicators(&self.snapshot, &snap, self.snapshot_initialized);
                self.snapshot = snap;
                self.snapshot_initialized = true;
                if reveal {
                    return self.trigger_indicator_reveal();
                }
            }
            Message::RingHovered => {
                let idx = self.layout_index;
                return Task::batch([
                    self.trigger_indicator_reveal(),
                    Task::perform(telemetry::collect_snapshot(idx), |s| {
                        cosmic::action::app(Message::SnapshotLoaded(s))
                    }),
                ]);
            }
            Message::HideIndicators(token) => {
                if self.indicator_timer_token == token {
                    self.start_morph(0.0, Instant::now());
                }
            }
            Message::AnimateTick(now) => {
                self.step_morph(now);
                self.step_tab_anim(now);
                if let Some(id) = self.step_popup_anim(now) {
                    return destroy_popup(id);
                }
            }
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
                let new_id = window::Id::unique();
                self.popup.replace(new_id);
                self.popup_anim_val = 0.0;
                self.start_popup_open(Instant::now());
                let mut popup_settings =
                    self.core
                        .applet
                        .get_popup_settings(main_id, new_id, None, None, None);
                popup_settings.positioner.size_limits = Limits::NONE
                    .min_width(364.0)
                    .max_width(364.0)
                    .min_height(320.0)
                    .max_height(980.0);
                return get_popup(popup_settings);
            }
            Message::ClosePopup => {
                if self.popup.is_some() && !self.closing_popup {
                    self.start_popup_close(Instant::now());
                }
            }
            Message::PopupClosed(id) => {
                if self.popup.as_ref() == Some(&id) {
                    self.popup = None;
                    self.popup_anim = None;
                    self.popup_anim_val = 0.0;
                    self.closing_popup = false;
                }
            }
            Message::SelectTab(tab) => {
                if self.active_tab != tab {
                    self.active_tab = tab;
                    self.start_tab_anim(Instant::now());
                }
            }
            Message::CycleLayout => {
                let count = self.snapshot.layouts.len().max(1);
                let next = (self.layout_index + 1) % count;
                if let Some(kl) = &self.keyboard_layout {
                    kl.set_group(next as u32);
                    if let Some(backend) = kl.backend().upgrade() {
                        let _ = backend.flush();
                    }
                    self.layout_index = next;
                    self.snapshot.layout_index = next;
                } else if let Some(conn) = crate::connect_host_wayland() {
                    self.wayland_connection = Some(conn);
                }
            }
            Message::WaylandConnection(backend) => {
                if self.wayland_connection.is_none() {
                    self.wayland_connection = Some(Connection::from_backend(backend));
                }
            }
            Message::Wayland(evt) => match evt {
                wayland::Event::KeyboardLayout(kl) => {
                    self.keyboard_layout = Some(kl);
                }
                wayland::Event::Group(group) => {
                    self.layout_index = group;
                    self.snapshot.layout_index = group;
                }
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
                    self.popup_anim = None;
                    self.popup_anim_val = 0.0;
                    self.closing_popup = false;
                    return destroy_popup(id);
                }
            }
            Message::OpenDisplayMode => {
                telemetry::open_display_mode();
                if let Some(id) = self.popup.take() {
                    self.popup_anim = None;
                    self.popup_anim_val = 0.0;
                    self.closing_popup = false;
                    return destroy_popup(id);
                }
            }
            Message::Power(cmd) => {
                let close_task = if let Some(id) = self.popup.take() {
                    self.popup_anim = None;
                    self.popup_anim_val = 0.0;
                    self.closing_popup = false;
                    destroy_popup(id)
                } else {
                    Task::none()
                };
                telemetry::run_power_cmd(cmd);
                return close_task;
            }
            Message::Notification(evt) => match evt {
                notifications::Event::Received { item, replaces_id } => {
                    notifications::upsert_notification(&mut self.notifications, item, replaces_id);
                }
                notifications::Event::Closed(id) => {
                    self.notifications.retain(|n| n.id != id);
                }
            },
            Message::DismissNotification(id) => {
                self.notifications.retain(|n| n.id != id);
                notifications::close_notification_remote(id);
            }
            Message::ClearNotifications => {
                for n in self.notifications.drain(..) {
                    notifications::close_notification_remote(n.id);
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

        let content: Element<'_, Message> = if self.popup.is_some() && !in_overflow {
            // Morph top hub widget into Power / Reboot / Lock controls while drawer is open.
            let bar_alpha = self.popup_anim_val.clamp(0.15, 1.0);
            let pwr_btn = circle_action_button(
                "system-shutdown-symbolic",
                true,
                bar_alpha,
                Message::Power(PowerCmd::Shutdown),
            );
            let rbt_btn = circle_action_button(
                "system-reboot-symbolic",
                false,
                bar_alpha,
                Message::Power(PowerCmd::Reboot),
            );
            let lck_btn = circle_action_button(
                "system-lock-screen-symbolic",
                false,
                bar_alpha,
                Message::Power(PowerCmd::Lock),
            );
            let pwr_slot: Element<'_, Message> = container(pwr_btn)
                .width(Length::Fixed(TOP_SLOT_SIZE))
                .height(Length::Fixed(TOP_SLOT_SIZE))
                .center_x(Length::Fixed(TOP_SLOT_SIZE))
                .center_y(Length::Fixed(TOP_SLOT_SIZE))
                .into();
            let rbt_slot: Element<'_, Message> = container(rbt_btn)
                .width(Length::Fixed(TOP_SLOT_SIZE))
                .center_x(Length::Fixed(TOP_SLOT_SIZE))
                .padding(Padding {
                    top: 2.0,
                    right: 0.0,
                    bottom: 0.0,
                    left: 0.0,
                })
                .into();
            let lck_slot: Element<'_, Message> = container(lck_btn)
                .width(Length::Fixed(TOP_SLOT_SIZE))
                .center_x(Length::Fixed(TOP_SLOT_SIZE))
                .padding(Padding {
                    top: 6.0,
                    right: 0.0,
                    bottom: 0.0,
                    left: 0.0,
                })
                .into();
            let close_trigger = mouse_area(
                applet_column::Column::with_children([pwr_slot, rbt_slot, lck_slot])
                    .spacing(0)
                    .align_x(Alignment::Center)
                    .padding(HUB_OUTER_PAD),
            )
            .on_right_press(Message::ClosePopup);
            close_trigger.into()
        } else {
            let side = if in_overflow {
                self.core
                    .applet
                    .suggested_bounds
                    .as_ref()
                    .map_or(37.0, |c| c.width.min(c.height).clamp(28.0, 48.0))
            } else {
                48.0
            };
            let btn_pad: u16 = if in_overflow { 0 } else { 2 };
            let ring_canvas = Canvas::new(TelemetryRing {
                snapshot: self.snapshot.clone(),
                morph: self.ring_morph,
                on_hover: Message::RingHovered,
            })
            .width(Length::Fixed(side))
            .height(Length::Fixed(side));

            let labels = container(
                column![
                    text(&self.snapshot.time_str)
                        .size(if in_overflow { 10 } else { 11 })
                        .class(theme::Text::Color(Color::WHITE)),
                    text(self.snapshot.current_layout())
                        .size(if in_overflow { 8 } else { 9 })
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
                .padding(btn_pad)
                .class(theme::Button::AppletIcon);
            if in_overflow {
                ring_btn.into()
            } else {
                let ring_slot = container(ring_btn)
                    .width(Length::Fixed(TOP_SLOT_SIZE))
                    .height(Length::Fixed(TOP_SLOT_SIZE))
                    .center_x(Length::Fixed(TOP_SLOT_SIZE))
                    .center_y(Length::Fixed(TOP_SLOT_SIZE));
                container(ring_slot).padding(HUB_OUTER_PAD).into()
            }
        };

        if in_overflow {
            content
        } else {
            self.core.applet.autosize_window(content).into()
        }
    }

    fn view_window(&self, _id: window::Id) -> Element<'_, Self::Message> {
        let p = self.popup_anim_val.clamp(0.0, 1.0);
        let p_header = stagger_progress(p, 0.0, 0.72);
        let p_controls = stagger_progress(p, 0.10, 0.86);
        let p_body = stagger_progress(p, 0.18, 1.0) * self.tab_anim_val.clamp(0.0, 1.0);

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
        let status_header = styled_card_alpha(
            row![
                text(&self.snapshot.time_str)
                    .size(16)
                    .class(theme::Text::Color(fade_color(Color::WHITE, p_header))),
                text(&self.snapshot.date_str)
                    .size(11)
                    .class(theme::Text::Color(fade_color(
                        Color::from_rgba(0.80, 0.85, 0.88, 0.78),
                        p_header,
                    ))),
                space::horizontal(),
                button::custom(
                    text(self.snapshot.current_layout())
                        .size(11)
                        .class(theme::Text::Color(fade_color(CYAN, p_header)))
                )
                .on_press(Message::CycleLayout)
                .padding([2, 6])
                .class(pill_button_class(false)),
                icon::from_name(net_icon).symbolic(true).size(15),
                icon::from_name(bt_icon).symbolic(true).size(15),
                icon::from_name(sound_icon).symbolic(true).size(15),
                text(bat_label)
                    .size(11)
                    .class(theme::Text::Color(fade_color(
                        Color::from_rgb8(0x4C, 0xD9, 0x64),
                        p_header,
                    ))),
            ]
            .spacing(7)
            .align_y(Alignment::Center),
            [8, 12],
            p_header,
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
        let notif_tab_label = if self.notifications.is_empty() {
            notif_label.to_owned()
        } else {
            format!("{notif_label} ({})", self.notifications.len())
        };

        let tabs = row![
            button::custom(text(cc_label).size(12).center().width(Length::Fill))
                .on_press(Message::SelectTab(HubTab::ControlCenter))
                .width(Length::FillPortion(1))
                .padding([6, 8])
                .class(pill_button_class(self.active_tab == HubTab::ControlCenter)),
            button::custom(text(notif_tab_label).size(12).center().width(Length::Fill))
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
            round_icon_badge("display-brightness-symbolic", Message::OpenSettings("displays")),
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

        let controls_card = styled_card_alpha(
            column![tabs, brightness_row, volume_row].spacing(10),
            [10, 12],
            p_controls,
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
                        if self.is_uk {
                            "Дисплеї та монітори"
                        } else {
                            "Displays"
                        },
                        "displays",
                    ),
                    settings_action_row(
                        "display-projector-symbolic",
                        if self.is_uk {
                            "Режим моніторів"
                        } else {
                            "Display mode"
                        },
                        Message::OpenDisplayMode,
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
                        "date-time",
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

                styled_card_alpha(
                    scrollable::vertical(rows).height(Length::Shrink),
                    [10, 10],
                    p_body,
                )
            }
            HubTab::Notifications => {
                let empty_msg = if self.is_uk {
                    "Поки що порожньо..."
                } else {
                    "Here is empty..."
                };
                let clear_lbl = if self.is_uk {
                    "Очистити все"
                } else {
                    "Clear all"
                };
                let open_notif_lbl = if self.is_uk {
                    "Налаштування сповіщень"
                } else {
                    "Notification settings"
                };

                let mut header_row = row![
                    text(notif_label)
                        .size(14)
                        .class(theme::Text::Color(fade_color(Color::WHITE, p_body))),
                    space::horizontal().width(Length::Fill),
                ]
                .align_y(Alignment::Center);
                if !self.notifications.is_empty() {
                    header_row = header_row.push(
                        button::custom(text(clear_lbl).size(11))
                            .on_press(Message::ClearNotifications)
                            .padding([4, 9])
                            .class(pill_button_class(false)),
                    );
                }

                let list_area: Element<'_, Message> = if self.notifications.is_empty() {
                    container(
                        text(empty_msg)
                            .size(13)
                            .class(theme::Text::Color(fade_color(
                                Color::from_rgba(0.85, 0.89, 0.92, 0.65),
                                p_body,
                            ))),
                    )
                    .center_x(Length::Fill)
                    .center_y(Length::Fixed(180.0))
                    .into()
                } else {
                    let mut col = column![].spacing(8);
                    for item in &self.notifications {
                        col = col.push(notification_card(item, p_body));
                    }
                    scrollable::vertical(col)
                        .height(Length::Fixed(240.0))
                        .into()
                };

                let inner = column![
                    header_row,
                    list_area,
                    button::custom(text(open_notif_lbl).size(12).center().width(Length::Fill))
                        .on_press(Message::OpenSettings("desktop"))
                        .width(Length::Fill)
                        .padding([6, 10])
                        .class(pill_button_class(false)),
                ]
                .spacing(10);
                styled_card_alpha(inner, [12, 12], p_body)
            }
        };

        let card_spacing = 8.0 + (1.0 - p) * 6.0;
        let root = column![status_header, controls_card, body_card]
            .spacing(card_spacing)
            .padding(10)
            .width(Length::Fixed(348.0));

        let hub_card = container(root).style(move |_| container::Style {
            background: Some(fade_color(Color::from_rgba(0.04, 0.055, 0.075, 0.88), p).into()),
            text_color: Some(fade_color(Color::WHITE, p)),
            icon_color: Some(fade_color(Color::WHITE, p)),
            border: Border {
                radius: 14.0.into(),
                width: 1.0,
                color: fade_color(Color::from_rgba(0.216, 0.780, 0.788, 0.28), p),
            },
            ..Default::default()
        });

        let slide_x = (1.0 - p) * 6.0;
        let slide_y = (1.0 - p) * 14.0;
        let framed = container(hub_card)
            .padding(Padding {
                top: 10.0 + slide_y,
                right: 10.0 + slide_x,
                bottom: (10.0 - slide_y * 0.4).max(2.0),
                left: (6.0 - slide_x).max(0.0),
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
    alpha: f32,
    msg: Message,
) -> Element<'a, Message> {
    let icon_w = icon::from_name(icon_name).symbolic(true).size(20);
    let badge = container(icon_w)
        .width(Length::Fixed(44.0))
        .height(Length::Fixed(44.0))
        .center_x(Length::Fixed(44.0))
        .center_y(Length::Fixed(44.0))
        .style(move |_| container::Style {
            background: Some(fade_color(PANEL_BTN_BG, alpha).into()),
            icon_color: Some(fade_color(
                if highlight_ring { CYAN } else { Color::WHITE },
                alpha,
            )),
            border: Border {
                radius: 22.0.into(),
                width: if highlight_ring { 2.0 } else { 1.0 },
                color: fade_color(
                    if highlight_ring {
                        CYAN
                    } else {
                        Color::from_rgba(0.22, 0.45, 0.48, 0.55)
                    },
                    alpha,
                ),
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

fn settings_action_row<'a>(
    icon_name: &'static str,
    label: &'static str,
    msg: Message,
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
        .on_press(msg)
        .width(Length::Fill)
        .class(theme::Button::MenuItem)
        .into()
}

fn settings_nav_row<'a>(
    icon_name: &'static str,
    label: &'static str,
    page: &'static str,
) -> Element<'a, Message> {
    settings_action_row(icon_name, label, Message::OpenSettings(page))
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

fn styled_card_alpha<'a>(
    content: impl Into<Element<'a, Message>>,
    pad: [u16; 2],
    alpha: f32,
) -> Element<'a, Message> {
    container(content)
        .padding([pad[0], pad[1]])
        .width(Length::Fill)
        .style(move |_| container::Style {
            background: Some(fade_color(CARD_BG, alpha).into()),
            text_color: Some(fade_color(Color::WHITE, alpha)),
            icon_color: Some(fade_color(Color::WHITE, alpha)),
            border: Border {
                radius: 12.0.into(),
                width: 1.0,
                color: fade_color(Color::from_rgba(0.216, 0.780, 0.788, 0.30), alpha),
            },
            ..Default::default()
        })
        .into()
}

fn notification_card<'a>(item: &'a NotificationItem, alpha: f32) -> Element<'a, Message> {
    let icon_name = if item.app_icon.is_empty() {
        "dialog-information-symbolic"
    } else {
        item.app_icon.as_str()
    };

    let close_btn = button::custom(
        icon::from_name("window-close-symbolic")
            .size(12),
    )
    .on_press(Message::DismissNotification(item.id))
    .padding(3)
    .class(theme::Button::AppletIcon);

    let top = row![
        icon::from_name(icon_name).size(14),
        text(item.app_name.as_str())
            .size(11)
            .class(theme::Text::Color(fade_color(CYAN, alpha))),
        space::horizontal().width(Length::Fill),
        text(item.time_str.as_str())
            .size(10)
            .class(theme::Text::Color(fade_color(
                Color::from_rgba(0.76, 0.84, 0.88, 0.70),
                alpha,
            ))),
        close_btn,
    ]
    .spacing(6)
    .align_y(Alignment::Center);

    let mut content = column![top].spacing(4);
    if !item.summary.is_empty() {
        content = content.push(
            text(item.summary.as_str())
                .size(12)
                .class(theme::Text::Color(fade_color(Color::WHITE, alpha))),
        );
    }
    if !item.body.is_empty() {
        content = content.push(
            text(item.body.as_str())
                .size(11)
                .class(theme::Text::Color(fade_color(
                    Color::from_rgba(0.84, 0.90, 0.93, 0.82),
                    alpha,
                ))),
        );
    }

    container(content)
        .padding([8, 10])
        .width(Length::Fill)
        .style(move |_| container::Style {
            background: Some(fade_color(Color::from_rgba(0.06, 0.085, 0.11, 0.82), alpha).into()),
            border: Border {
                radius: Radius::from(10.0),
                width: 1.0,
                color: fade_color(Color::from_rgba(0.216, 0.780, 0.788, 0.24), alpha),
            },
            ..Default::default()
        })
        .into()
}

fn fade_color(mut color: Color, alpha: f32) -> Color {
    color.a *= alpha.clamp(0.0, 1.0);
    color
}

fn stagger_progress(progress: f32, start: f32, end: f32) -> f32 {
    let span = (end - start).max(0.001);
    ((progress - start) / span).clamp(0.0, 1.0)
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

impl EonHub {
    fn trigger_indicator_reveal(&mut self) -> Task<cosmic::Action<Message>> {
        self.start_morph(1.0, Instant::now());
        self.indicator_timer_token = self.indicator_timer_token.wrapping_add(1);
        let token = self.indicator_timer_token;
        Task::perform(
            async move {
                tokio::time::sleep(Duration::from_secs(INDICATOR_REVEAL_SECS)).await;
                token
            },
            |t| cosmic::action::app(Message::HideIndicators(t)),
        )
    }

    fn start_morph(&mut self, target: f32, now: Instant) {
        let clamped_target = target.clamp(0.0, 1.0);
        if let Some(anim) = self.morph_anim
            && (anim.to - clamped_target).abs() < 0.001
        {
            return;
        }
        let dist = (clamped_target - self.ring_morph).abs();
        if self.morph_anim.is_none() && dist < 0.001 {
            return;
        }
        let base_ms = if clamped_target > self.ring_morph {
            MORPH_OPEN_MS
        } else {
            MORPH_CLOSE_MS
        };
        let dur_ms = (base_ms * dist).max(80.0).round() as u64;
        self.morph_anim = Some(MorphAnim {
            from: self.ring_morph,
            to: clamped_target,
            started_at: now,
            duration: Duration::from_millis(dur_ms),
        });
    }

    fn step_morph(&mut self, now: Instant) {
        let Some(anim) = self.morph_anim else {
            return;
        };
        let total = anim.duration.as_secs_f32().max(0.001);
        let raw = (now.saturating_duration_since(anim.started_at).as_secs_f32() / total)
            .clamp(0.0, 1.0);
        let eased = ease_in_out_cubic(raw);
        self.ring_morph = anim.from + (anim.to - anim.from) * eased;
        if raw >= 1.0 {
            self.ring_morph = anim.to;
            self.morph_anim = None;
        }
    }

    fn start_popup_open(&mut self, now: Instant) {
        self.closing_popup = false;
        let dist = (1.0 - self.popup_anim_val).abs().max(0.15);
        let dur_ms = (POPUP_OPEN_MS * dist).max(60.0).round() as u64;
        self.popup_anim = Some(MorphAnim {
            from: self.popup_anim_val,
            to: 1.0,
            started_at: now,
            duration: Duration::from_millis(dur_ms),
        });
    }

    fn start_popup_close(&mut self, now: Instant) {
        self.closing_popup = true;
        let dist = self.popup_anim_val.abs().max(0.15);
        let dur_ms = (POPUP_CLOSE_MS * dist).max(50.0).round() as u64;
        self.popup_anim = Some(MorphAnim {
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

    fn start_tab_anim(&mut self, now: Instant) {
        self.tab_anim_val = 0.0;
        self.tab_anim = Some(MorphAnim {
            from: 0.0,
            to: 1.0,
            started_at: now,
            duration: Duration::from_millis(TAB_SWITCH_MS as u64),
        });
    }

    fn step_tab_anim(&mut self, now: Instant) {
        let Some(anim) = self.tab_anim else {
            return;
        };
        let total = anim.duration.as_secs_f32().max(0.001);
        let raw = (now.saturating_duration_since(anim.started_at).as_secs_f32() / total)
            .clamp(0.0, 1.0);
        self.tab_anim_val = anim.from + (anim.to - anim.from) * ease_out_cubic(raw);
        if raw >= 1.0 {
            self.tab_anim_val = anim.to;
            self.tab_anim = None;
        }
    }
}

fn ease_in_out_cubic(t: f32) -> f32 {
    let x = t.clamp(0.0, 1.0);
    if x < 0.5 {
        4.0 * x * x * x
    } else {
        1.0 - (-2.0 * x + 2.0).powi(3) * 0.5
    }
}

fn ease_out_cubic(t: f32) -> f32 {
    let x = 1.0 - t.clamp(0.0, 1.0);
    1.0 - x * x * x
}

fn ease_in_cubic(t: f32) -> f32 {
    let x = t.clamp(0.0, 1.0);
    x * x * x
}

fn should_reveal_indicators(
    prev: &TelemetrySnapshot,
    next: &TelemetrySnapshot,
    initialized: bool,
) -> bool {
    if !initialized {
        return next.cam_active || next.mic_active;
    }

    let battery_threshold_crossed = !next.battery_charging
        && match (prev.battery_pct, next.battery_pct) {
            (Some(old), Some(cur)) => {
                [50_u8, 25_u8].into_iter().any(|lvl| old > lvl && cur <= lvl)
            }
            _ => false,
        };

    let charging_changed =
        prev.battery_pct.is_some() && next.battery_pct.is_some() && prev.battery_charging != next.battery_charging;
    let media_activated = (!prev.cam_active && next.cam_active) || (!prev.mic_active && next.mic_active);
    let bt_connection_changed = prev.bt_connected != next.bt_connected;
    let net_connectivity_changed = (prev.net_kind == NetKind::Offline)
        != (next.net_kind == NetKind::Offline)
        || (prev.net_bars() >= 2 && matches!(next.net_kind, NetKind::Wifi(0..=1)));

    battery_threshold_crossed
        || charging_changed
        || media_activated
        || bt_connection_changed
        || net_connectivity_changed
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn suppresses_non_privacy_diffs_on_initial_snapshot() {
        let base = TelemetrySnapshot::default();
        let first = TelemetrySnapshot {
            battery_pct: Some(50),
            wifi_enabled: true,
            net_kind: NetKind::Wifi(3),
            bt_connected: true,
            ..TelemetrySnapshot::default()
        };
        assert!(!should_reveal_indicators(&base, &first, false));

        let with_mic = TelemetrySnapshot {
            mic_active: true,
            ..first
        };
        assert!(should_reveal_indicators(&base, &with_mic, false));
    }

    #[test]
    fn triggers_on_50_and_25_discharge_and_media_activation() {
        let s51 = TelemetrySnapshot {
            battery_pct: Some(51),
            net_kind: NetKind::Wifi(4),
            ..TelemetrySnapshot::default()
        };
        let s50 = TelemetrySnapshot {
            battery_pct: Some(50),
            ..s51.clone()
        };
        let s49 = TelemetrySnapshot {
            battery_pct: Some(49),
            ..s50.clone()
        };
        let s26 = TelemetrySnapshot {
            battery_pct: Some(26),
            ..s49.clone()
        };
        let s25 = TelemetrySnapshot {
            battery_pct: Some(25),
            ..s26.clone()
        };

        assert!(should_reveal_indicators(&s51, &s50, true));
        assert!(!should_reveal_indicators(&s50, &s49, true));
        assert!(should_reveal_indicators(&s26, &s25, true));

        // Signal bar jitter (4 -> 3) must not trigger, while sharp signal drop (<=1 bar) or offline must.
        let bar_jitter = TelemetrySnapshot {
            net_kind: NetKind::Wifi(3),
            ..s25.clone()
        };
        assert!(!should_reveal_indicators(&s25, &bar_jitter, true));

        let weak_signal = TelemetrySnapshot {
            net_kind: NetKind::Wifi(1),
            ..bar_jitter.clone()
        };
        assert!(should_reveal_indicators(&bar_jitter, &weak_signal, true));

        let offline = TelemetrySnapshot {
            net_kind: NetKind::Offline,
            ..weak_signal.clone()
        };
        assert!(should_reveal_indicators(&weak_signal, &offline, true));

        let cam_on = TelemetrySnapshot {
            cam_active: true,
            ..s25.clone()
        };
        assert!(should_reveal_indicators(&s25, &cam_on, true));
        assert!(!should_reveal_indicators(&cam_on, &s25, true));
    }

    #[test]
    fn eases_and_reverses_morph_animation_cleanly() {
        assert!((ease_in_out_cubic(0.0) - 0.0).abs() < 1e-6);
        assert!((ease_in_out_cubic(0.5) - 0.5).abs() < 1e-6);
        assert!((ease_in_out_cubic(1.0) - 1.0).abs() < 1e-6);
        assert!(ease_in_out_cubic(0.25) < ease_in_out_cubic(0.75));

        let mut hub = EonHub::default();
        assert_eq!(hub.ring_morph, 0.0);
        assert!(hub.morph_anim.is_none());

        let t0 = Instant::now();
        hub.start_morph(1.0, t0);
        assert!(hub.morph_anim.is_some());

        // Advance halfway through open animation.
        let t_mid = t0 + Duration::from_millis(190);
        hub.step_morph(t_mid);
        assert!(hub.ring_morph > 0.05 && hub.ring_morph < 0.95);
        assert!(hub.morph_anim.is_some());

        // Redundant same-target start must not reset current progress.
        hub.start_morph(1.0, t_mid);
        let prev = hub.ring_morph;

        // Reversing mid-flight must start cleanly from current progress and finish at 0.0.
        hub.start_morph(0.0, t_mid);
        assert!((hub.ring_morph - prev).abs() < 1e-6);
        hub.step_morph(t_mid + Duration::from_millis(600));
        assert_eq!(hub.ring_morph, 0.0);
        assert!(hub.morph_anim.is_none());
    }

    #[test]
    fn animates_popup_open_close_and_tab_fade() {
        let mut hub = EonHub::default();
        let pid = window::Id::unique();
        hub.popup = Some(pid);

        let t0 = Instant::now();
        hub.start_popup_open(t0);
        assert!(!hub.closing_popup);
        assert!(hub.step_popup_anim(t0 + Duration::from_millis(90)).is_none());
        assert!(hub.popup_anim_val > 0.3 && hub.popup_anim_val < 1.0);
        assert!(hub.step_popup_anim(t0 + Duration::from_millis(260)).is_none());
        assert_eq!(hub.popup_anim_val, 1.0);
        assert!(hub.popup_anim.is_none());

        let t1 = t0 + Duration::from_millis(300);
        hub.start_popup_close(t1);
        assert!(hub.closing_popup);
        assert!(hub.step_popup_anim(t1 + Duration::from_millis(60)).is_none());
        assert_eq!(hub.step_popup_anim(t1 + Duration::from_millis(200)), Some(pid));
        assert!(hub.popup.is_none());
        assert!(!hub.closing_popup);
        assert_eq!(hub.popup_anim_val, 0.0);

        hub.start_tab_anim(t1);
        assert_eq!(hub.tab_anim_val, 0.0);
        hub.step_tab_anim(t1 + Duration::from_millis(200));
        assert_eq!(hub.tab_anim_val, 1.0);
    }
}
