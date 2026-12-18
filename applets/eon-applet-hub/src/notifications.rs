//! Live session D-Bus notification feed for `eon-applet-hub`.
//!
//! Spawns `/usr/libexec/eon-notify-bridge` (a passive `BecomeMonitor` observer on the
//! session bus) so both native system notifications and Flatpak portal notifications
//! appear in the Control Center without interfering with `cosmic-notifications` toasts.

use std::any::TypeId;
use std::io::{BufRead, BufReader};
use std::path::Path;
use std::process::{Command, Stdio};
use std::thread;
use std::time::Duration;

use cosmic::iced;
use cosmic::iced::futures::{SinkExt, channel::mpsc, executor::block_on};

pub const BRIDGE_PATH: &str = "/usr/libexec/eon-notify-bridge";
pub const MAX_NOTIFICATIONS: usize = 50;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NotificationItem {
    pub id: u32,
    pub app_name: String,
    pub app_icon: String,
    pub summary: String,
    pub body: String,
    pub time_str: String,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Event {
    Received {
        item: NotificationItem,
        replaces_id: u32,
    },
    Closed(u32),
}

pub fn subscription() -> iced::Subscription<Event> {
    iced::Subscription::run_with(TypeId::of::<Event>(), |_| {
        iced::stream::channel(32, |sender| async move {
            thread::spawn(move || bridge_loop(sender));
        })
    })
}

fn bridge_loop(mut sender: mpsc::Sender<Event>) {
    loop {
        if !Path::new(BRIDGE_PATH).is_file() {
            thread::sleep(Duration::from_secs(5));
            continue;
        }

        let mut child = match Command::new(BRIDGE_PATH)
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
        {
            Ok(c) => c,
            Err(_) => {
                thread::sleep(Duration::from_secs(4));
                continue;
            }
        };

        if let Some(stdout) = child.stdout.take() {
            let reader = BufReader::new(stdout);
            for line_res in reader.lines() {
                let Ok(line) = line_res else {
                    break;
                };
                if let Some(evt) = parse_bridge_line(&line)
                    && block_on(sender.send(evt)).is_err()
                {
                    let _ = child.kill();
                    let _ = child.wait();
                    return;
                }
            }
        }

        let _ = child.wait();
        thread::sleep(Duration::from_secs(3));
    }
}

pub fn parse_bridge_line(line: &str) -> Option<Event> {
    let mut parts = line.split('\t');
    match parts.next()? {
        "N" => {
            let id = parts.next()?.parse::<u32>().ok()?;
            let replaces_id = parts.next()?.parse::<u32>().ok()?;
            let app_name = parts.next()?.to_owned();
            let app_icon = parts.next()?.to_owned();
            let summary = parts.next()?.to_owned();
            let body = parts.next()?.to_owned();
            let time_str = parts.next()?.to_owned();
            Some(Event::Received {
                item: NotificationItem {
                    id,
                    app_name,
                    app_icon,
                    summary,
                    body,
                    time_str,
                },
                replaces_id,
            })
        }
        "C" => {
            let id = parts.next()?.parse::<u32>().ok()?;
            Some(Event::Closed(id))
        }
        _ => None,
    }
}

pub fn upsert_notification(
    list: &mut Vec<NotificationItem>,
    item: NotificationItem,
    replaces_id: u32,
) {
    if replaces_id > 0 {
        list.retain(|n| n.id != replaces_id);
    }
    list.retain(|n| n.id != item.id);
    list.insert(0, item);
    if list.len() > MAX_NOTIFICATIONS {
        list.truncate(MAX_NOTIFICATIONS);
    }
}

pub fn close_notification_remote(id: u32) {
    // Only forward real daemon-assigned IDs (synthetic IDs start at 0x8000_0000).
    if id >= 0x8000_0000 {
        return;
    }
    let arg = format!("uint32:{id}");
    let _ = Command::new("dbus-send")
        .args([
            "--session",
            "--type=method_call",
            "--dest=org.freedesktop.Notifications",
            "/org/freedesktop/Notifications",
            "org.freedesktop.Notifications.CloseNotification",
            &arg,
        ])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_notify_and_close_lines() {
        let evt = parse_bridge_line("N\t12\t0\tEon OS\tupdate-manager\tTitle\tBody\t13:45").unwrap();
        assert_eq!(
            evt,
            Event::Received {
                item: NotificationItem {
                    id: 12,
                    app_name: "Eon OS".into(),
                    app_icon: "update-manager".into(),
                    summary: "Title".into(),
                    body: "Body".into(),
                    time_str: "13:45".into(),
                },
                replaces_id: 0,
            }
        );
        assert_eq!(parse_bridge_line("C\t12"), Some(Event::Closed(12)));
        assert_eq!(parse_bridge_line("bad"), None);
    }

    #[test]
    fn upserts_and_replaces_in_newest_first_order() {
        let mut list = Vec::new();
        upsert_notification(
            &mut list,
            NotificationItem {
                id: 1,
                app_name: "A".into(),
                app_icon: String::new(),
                summary: "First".into(),
                body: String::new(),
                time_str: "10:00".into(),
            },
            0,
        );
        upsert_notification(
            &mut list,
            NotificationItem {
                id: 2,
                app_name: "B".into(),
                app_icon: String::new(),
                summary: "Updated".into(),
                body: String::new(),
                time_str: "10:01".into(),
            },
            1,
        );
        assert_eq!(list.len(), 1);
        assert_eq!(list[0].id, 2);
        assert_eq!(list[0].summary, "Updated");
    }
}
