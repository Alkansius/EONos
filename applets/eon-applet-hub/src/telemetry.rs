use std::fs;
use std::path::{Path, PathBuf};
use std::process::Stdio;
use tokio::process::Command;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum NetKind {
    Wifi(u8),
    Ethernet,
    Offline,
}

#[derive(Debug, Clone)]
pub struct TelemetrySnapshot {
    pub time_str: String,
    pub date_str: String,
    pub layouts: Vec<String>,
    pub layout_index: usize,
    pub battery_pct: Option<u8>,
    pub battery_charging: bool,
    pub wifi_enabled: bool,
    pub net_kind: NetKind,
    pub bt_enabled: bool,
    pub bt_connected: bool,
    pub cam_active: bool,
    pub mic_active: bool,
    pub volume_pct: f32,
    pub muted: bool,
    pub brightness_pct: f32,
    pub backlight_name: Option<String>,
    pub backlight_max: u64,
}

impl Default for TelemetrySnapshot {
    fn default() -> Self {
        Self {
            time_str: "00:00".to_owned(),
            date_str: "01.01.2026".to_owned(),
            layouts: vec!["En".to_owned()],
            layout_index: 0,
            battery_pct: None,
            battery_charging: false,
            wifi_enabled: false,
            net_kind: NetKind::Offline,
            bt_enabled: false,
            bt_connected: false,
            cam_active: false,
            mic_active: false,
            volume_pct: 0.70,
            muted: false,
            brightness_pct: 0.75,
            backlight_name: None,
            backlight_max: 0,
        }
    }
}

impl TelemetrySnapshot {
    pub fn current_layout(&self) -> &str {
        self.layouts
            .get(self.layout_index % self.layouts.len().max(1))
            .map(String::as_str)
            .unwrap_or("En")
    }

    pub fn net_bars(&self) -> u8 {
        match self.net_kind {
            NetKind::Wifi(bars) => bars.min(4),
            NetKind::Ethernet => 4,
            NetKind::Offline => 0,
        }
    }
}

pub fn is_ukrainian_locale() -> bool {
    for var in ["LC_ALL", "LC_MESSAGES", "LANG"] {
        if let Ok(val) = std::env::var(var)
            && !val.is_empty()
        {
            return val.to_ascii_lowercase().starts_with("uk");
        }
    }
    false
}

fn detect_system_timezone() -> Option<String> {
    if let Ok(target) = fs::read_link("/etc/localtime") {
        let target_str = target.to_string_lossy();
        if let Some((_, tz)) = target_str.split_once("zoneinfo/") {
            let tz = tz.trim().trim_start_matches('/');
            if !tz.is_empty() && !tz.contains("..") {
                return Some(tz.to_owned());
            }
        }
    }
    if let Ok(raw) = fs::read_to_string("/etc/timezone") {
        let tz = raw.trim();
        if !tz.is_empty() && !tz.contains("..") {
            return Some(tz.to_owned());
        }
    }
    None
}

fn current_local_time() -> jiff::ZonedDateTime {
    let now = jiff::ZonedDateTime::now();
    if let Some(tz_name) = detect_system_timezone()
        && let Ok(zoned) = now.in_tz(&tz_name)
    {
        return zoned;
    }
    now
}

pub async fn collect_snapshot(layout_index: usize) -> TelemetrySnapshot {
    let now = current_local_time();
    let time_str = now.strftime("%H:%M").to_string();
    let date_str = now.strftime("%d.%m.%Y").to_string();

    let layouts = read_xkb_layouts();
    let (battery_pct, battery_charging) = read_battery_sysfs();
    let wifi_enabled = read_rfkill_enabled("wlan").unwrap_or_else(has_wireless_iface);
    let net_kind = read_network_status();
    let (bt_enabled, bt_connected) = read_bluetooth_status();
    let (backlight_name, backlight_max, brightness_pct) = read_backlight_sysfs();

    let sink_out = run_capture("wpctl", &["get-volume", "@DEFAULT_AUDIO_SINK@"]).await;
    let (volume_pct, muted) = sink_out
        .as_deref()
        .and_then(parse_wpctl_volume)
        .unwrap_or((0.70, false));

    let source_out = run_capture("wpctl", &["get-volume", "@DEFAULT_AUDIO_SOURCE@"]).await;
    let mic_unmuted = source_out
        .as_deref()
        .and_then(parse_wpctl_volume)
        .is_some_and(|(v, m)| !m && v > 0.01);

    let (stream_mic, stream_cam) = match run_capture("wpctl", &["status"]).await {
        Some(status) => parse_wpctl_active_streams(&status),
        None => (false, false),
    };

    let mic_active = (stream_mic || read_alsa_capture_running()) && mic_unmuted;
    let cam_active = stream_cam || read_v4l2_active();

    TelemetrySnapshot {
        time_str,
        date_str,
        layouts,
        layout_index,
        battery_pct,
        battery_charging,
        wifi_enabled,
        net_kind,
        bt_enabled,
        bt_connected,
        cam_active,
        mic_active,
        volume_pct,
        muted,
        brightness_pct,
        backlight_name,
        backlight_max,
    }
}

async fn run_capture(bin: &str, args: &[&str]) -> Option<String> {
    let out = Command::new(bin)
        .args(args)
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()
        .await
        .ok()?;
    if !out.status.success() {
        return None;
    }
    Some(String::from_utf8_lossy(&out.stdout).into_owned())
}

pub fn spawn_detached(bin: &str, args: &[&str]) {
    let _ = std::process::Command::new(bin)
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn();
}

pub fn apply_volume(pct: f32) {
    let clamped = pct.clamp(0.0, 1.0);
    let arg = format!("{clamped:.2}");
    spawn_detached("wpctl", &["set-volume", "@DEFAULT_AUDIO_SINK@", &arg]);
}

pub fn toggle_audio_mute() {
    spawn_detached("wpctl", &["set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
}

pub fn apply_brightness(pct: f32, device: Option<&str>, max_val: u64) {
    let clamped = pct.clamp(0.05, 1.0);
    if let (Some(name), true) = (device, max_val > 0) {
        let raw = ((clamped * max_val as f32).round() as u64).max(1);
        let sys_path = Path::new("/sys/class/backlight").join(name).join("brightness");
        if fs::write(&sys_path, raw.to_string()).is_ok() {
            return;
        }
        let raw_s = raw.to_string();
        spawn_detached("brightnessctl", &["-d", name, "set", &raw_s]);
        // Use elogind/logind SetBrightness D-Bus call on session auto (no root needed).
        let raw_arg = format!("uint32:{raw}");
        spawn_detached(
            "dbus-send",
            &[
                "--system",
                "--type=method_call",
                "--dest=org.freedesktop.login1",
                "/org/freedesktop/login1/session/auto",
                "org.freedesktop.login1.Session.SetBrightness",
                "string:backlight",
                &format!("string:{name}"),
                &raw_arg,
            ],
        );
        return;
    }
    let pct_str = format!("{}%", (clamped * 100.0).round() as u32);
    spawn_detached("brightnessctl", &["set", &pct_str]);
}

pub fn toggle_wifi(enable: bool) {
    if enable {
        spawn_detached("rfkill", &["unblock", "wifi"]);
    }
    let state = if enable { "on" } else { "off" };
    spawn_detached("nmcli", &["radio", "wifi", state]);
}

pub fn toggle_bluetooth(enable: bool) {
    let state = if enable { "on" } else { "off" };
    spawn_detached("bluetoothctl", &["power", state]);
}

#[derive(Debug, Clone, Copy)]
pub enum PowerCmd {
    Shutdown,
    Reboot,
    Lock,
}

pub fn run_power_cmd(cmd: PowerCmd) {
    match cmd {
        PowerCmd::Shutdown => spawn_detached("cosmic-osd", &["shutdown"]),
        PowerCmd::Reboot => spawn_detached("loginctl", &["reboot"]),
        PowerCmd::Lock => {
            if Path::new("/usr/libexec/eon-lock-screen").exists() {
                spawn_detached("/usr/libexec/eon-lock-screen", &[]);
            } else {
                spawn_detached("loginctl", &["lock-session"]);
            }
        }
    }
}

pub fn open_settings_page(page_arg: &str) {
    if page_arg.is_empty() {
        spawn_detached("cosmic-settings", &[]);
    } else {
        spawn_detached("cosmic-settings", &[page_arg]);
    }
}

pub fn open_display_mode() {
    spawn_detached("cosmic-osd", &["display"]);
}

fn read_xkb_layouts() -> Vec<String> {
    let mut candidates = Vec::new();
    if let Ok(home) = std::env::var("HOME") {
        candidates.push(
            PathBuf::from(home).join(".config/cosmic/com.system76.CosmicComp/v1/xkb_config"),
        );
    }
    candidates.push(PathBuf::from(
        "/usr/share/cosmic/com.system76.CosmicComp/v1/xkb_config",
    ));

    for path in candidates {
        if let Ok(content) = fs::read_to_string(path) {
            let parsed = parse_xkb_layouts(&content);
            if !parsed.is_empty() {
                return parsed;
            }
        }
    }
    vec!["En".to_owned()]
}

pub fn parse_xkb_layouts(ron_content: &str) -> Vec<String> {
    if let Some(pos) = ron_content.find("layout:") {
        let rest = &ron_content[pos + "layout:".len()..];
        if let Some(start) = rest.find('"')
            && let Some(end) = rest[start + 1..].find('"')
        {
            let raw = &rest[start + 1..start + 1 + end];
            let mut out = Vec::new();
            for part in raw.split(',') {
                let code = part.trim();
                if !code.is_empty() {
                    out.push(format_layout_code(code));
                }
            }
            if !out.is_empty() {
                return out;
            }
        }
    }
    Vec::new()
}

fn format_layout_code(code: &str) -> String {
    match code.to_ascii_lowercase().as_str() {
        "us" | "gb" | "en" => "En".to_owned(),
        "ua" => "Uk".to_owned(),
        "md" => "Ro".to_owned(),
        "ge" => "Ka".to_owned(),
        "am" => "Hy".to_owned(),
        "kz" => "Kk".to_owned(),
        "se" => "Sv".to_owned(),
        "no" => "No".to_owned(),
        "cz" => "Cs".to_owned(),
        other => {
            let mut chars = other.chars();
            match chars.next() {
                Some(first) => {
                    let rest: String = chars.take(1).collect();
                    format!("{}{}", first.to_ascii_uppercase(), rest)
                }
                None => "En".to_owned(),
            }
        }
    }
}

pub fn parse_wpctl_volume(output: &str) -> Option<(f32, bool)> {
    let muted = output.contains("[MUTED]");
    let idx = output.find("Volume:")?;
    let rest = output[idx + "Volume:".len()..].trim();
    let num_token = rest.split_whitespace().next()?;
    let val = num_token.parse::<f32>().ok()?.clamp(0.0, 1.5);
    Some((val.min(1.0), muted))
}

pub fn parse_wireless_bars(proc_wireless: &str, active_ifaces: &[String]) -> Option<u8> {
    for line in proc_wireless.lines().skip(2) {
        let Some((iface_part, stats_part)) = line.split_once(':') else {
            continue;
        };
        let iface = iface_part.trim();
        if !active_ifaces.is_empty() && !active_ifaces.iter().any(|a| a == iface) {
            continue;
        }
        let mut cols = stats_part.split_whitespace();
        let _status = cols.next();
        if let Some(link_col) = cols.next() {
            let clean = link_col.trim_end_matches('.');
            if let Ok(q) = clean.parse::<f32>() {
                let bars = if q >= 55.0 {
                    4
                } else if q >= 40.0 {
                    3
                } else if q >= 22.0 {
                    2
                } else {
                    1
                };
                return Some(bars);
            }
        }
    }
    None
}

fn has_wireless_iface() -> bool {
    let Ok(entries) = fs::read_dir("/sys/class/net") else {
        return false;
    };
    entries
        .flatten()
        .any(|e| e.path().join("wireless").is_dir())
}

fn read_network_status() -> NetKind {
    let Ok(entries) = fs::read_dir("/sys/class/net") else {
        return NetKind::Offline;
    };

    let mut up_wifi = Vec::new();
    let mut has_wired_up = false;

    for entry in entries.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if name == "lo" {
            continue;
        }
        let state_path = entry.path().join("operstate");
        let is_up = fs::read_to_string(state_path)
            .map(|s| s.trim() == "up")
            .unwrap_or(false);
        if !is_up {
            continue;
        }
        if entry.path().join("wireless").is_dir() || name.starts_with("wl") {
            up_wifi.push(name);
        } else {
            has_wired_up = true;
        }
    }

    if !up_wifi.is_empty() {
        let bars = fs::read_to_string("/proc/net/wireless")
            .ok()
            .and_then(|txt| parse_wireless_bars(&txt, &up_wifi))
            .unwrap_or(4);
        NetKind::Wifi(bars)
    } else if has_wired_up {
        NetKind::Ethernet
    } else {
        NetKind::Offline
    }
}

fn read_rfkill_enabled(kind: &str) -> Option<bool> {
    let entries = fs::read_dir("/sys/class/rfkill").ok()?;
    let mut found = false;
    let mut any_unblocked = false;
    for entry in entries.flatten() {
        let p = entry.path();
        if let Ok(t) = fs::read_to_string(p.join("type"))
            && t.trim() == kind
        {
            found = true;
            let soft = fs::read_to_string(p.join("soft"))
                .map(|s| s.trim() == "0")
                .unwrap_or(true);
            let hard = fs::read_to_string(p.join("hard"))
                .map(|s| s.trim() == "0")
                .unwrap_or(true);
            if soft && hard {
                any_unblocked = true;
            }
        }
    }
    found.then_some(any_unblocked)
}

fn read_bluetooth_status() -> (bool, bool) {
    let enabled = read_rfkill_enabled("bluetooth").unwrap_or_else(|| {
        fs::read_dir("/sys/class/bluetooth")
            .map(|d| d.flatten().next().is_some())
            .unwrap_or(false)
    });
    let connected = fs::read_dir("/sys/class/bluetooth")
        .map(|d| {
            d.flatten()
                .any(|e| e.file_name().to_string_lossy().contains(':'))
        })
        .unwrap_or(false);
    (enabled, connected)
}

fn read_battery_sysfs() -> (Option<u8>, bool) {
    let Ok(entries) = fs::read_dir("/sys/class/power_supply") else {
        return (None, false);
    };
    for entry in entries.flatten() {
        let p = entry.path();
        let is_bat = fs::read_to_string(p.join("type"))
            .map(|s| s.trim() == "Battery")
            .unwrap_or(false);
        if !is_bat {
            continue;
        }
        let pct = fs::read_to_string(p.join("capacity"))
            .ok()
            .and_then(|s| s.trim().parse::<u8>().ok())
            .map(|v| v.min(100));
        let charging = fs::read_to_string(p.join("status"))
            .map(|s| matches!(s.trim(), "Charging" | "Full"))
            .unwrap_or(false);
        if pct.is_some() {
            return (pct, charging);
        }
    }
    (None, false)
}

fn backlight_type_rank(bl_type: &str) -> u8 {
    match bl_type.trim() {
        "raw" => 0,
        "platform" => 1,
        "firmware" => 2,
        _ => 3,
    }
}

fn read_backlight_sysfs() -> (Option<String>, u64, f32) {
    let Ok(entries) = fs::read_dir("/sys/class/backlight") else {
        return (None, 0, 0.75);
    };
    let mut best: Option<(u8, String, u64, f32)> = None;
    for entry in entries.flatten() {
        let p = entry.path();
        let name = entry.file_name().to_string_lossy().into_owned();
        let max_b = fs::read_to_string(p.join("max_brightness"))
            .ok()
            .and_then(|s| s.trim().parse::<u64>().ok())
            .unwrap_or(0);
        if max_b == 0 {
            continue;
        }
        let cur_b = fs::read_to_string(p.join("actual_brightness"))
            .ok()
            .and_then(|s| s.trim().parse::<u64>().ok())
            .or_else(|| {
                fs::read_to_string(p.join("brightness"))
                    .ok()
                    .and_then(|s| s.trim().parse::<u64>().ok())
            })
            .unwrap_or(0);
        let bl_type = fs::read_to_string(p.join("type")).unwrap_or_default();
        let rank = backlight_type_rank(&bl_type);
        let pct = (cur_b as f32 / max_b as f32).clamp(0.05, 1.0);
        let is_better = match &best {
            None => true,
            Some((best_rank, best_name, _, _)) => (rank, &name) < (*best_rank, best_name),
        };
        if is_better {
            best = Some((rank, name, max_b, pct));
        }
    }
    match best {
        Some((_, name, max_b, pct)) => (Some(name), max_b, pct),
        None => (None, 0, 0.75),
    }
}

fn read_alsa_capture_running() -> bool {
    let Ok(cards) = fs::read_dir("/proc/asound") else {
        return false;
    };
    for card in cards.flatten() {
        let cname = card.file_name().to_string_lossy().into_owned();
        if !cname.starts_with("card") {
            continue;
        }
        let Ok(pcms) = fs::read_dir(card.path()) else {
            continue;
        };
        for pcm in pcms.flatten() {
            let pname = pcm.file_name().to_string_lossy().into_owned();
            if !(pname.starts_with("pcm") && pname.ends_with('c')) {
                continue;
            }
            let Ok(subs) = fs::read_dir(pcm.path()) else {
                continue;
            };
            for sub in subs.flatten() {
                if let Ok(st) = fs::read_to_string(sub.path().join("status"))
                    && st.contains("state: RUNNING")
                {
                    return true;
                }
            }
        }
    }
    false
}

fn read_v4l2_active() -> bool {
    let Ok(entries) = fs::read_dir("/sys/class/video4linux") else {
        return false;
    };
    for entry in entries.flatten() {
        let dev_path = entry.path().join("device/power/runtime_status");
        if let Ok(st) = fs::read_to_string(dev_path)
            && st.trim() == "active"
        {
            return true;
        }
    }
    false
}

pub fn parse_wpctl_active_streams(status_output: &str) -> (bool, bool) {
    let mut in_audio = false;
    let mut in_video = false;
    let mut in_streams = false;
    let mut mic_active = false;
    let mut cam_active = false;

    for raw in status_output.lines() {
        let line = raw.trim();
        if line == "Audio" {
            in_audio = true;
            in_video = false;
            in_streams = false;
            continue;
        } else if line == "Video" {
            in_video = true;
            in_audio = false;
            in_streams = false;
            continue;
        } else if line == "Settings" {
            break;
        }
        if let Some(section) = line.strip_prefix("├─ ").or_else(|| line.strip_prefix("└─ ")) {
            in_streams = section.starts_with("Streams:");
            continue;
        }
        if in_streams && line.contains("[active]") {
            if in_audio && line.contains("capture") {
                mic_active = true;
            }
            if in_video {
                cam_active = true;
            }
        }
    }
    (mic_active, cam_active)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_wpctl_volume_and_mute() {
        assert_eq!(parse_wpctl_volume("Volume: 0.72"), Some((0.72, false)));
        assert_eq!(
            parse_wpctl_volume("Volume: 0.35 [MUTED]"),
            Some((0.35, true))
        );
        assert_eq!(parse_wpctl_volume("Volume: 1.25"), Some((1.0, false)));
    }

    #[test]
    fn parses_proc_wireless_quality_into_bars() {
        let sample = "\
Inter-| sta-|   Quality        |   Discarded packets
 face | tus | link level noise |  nwid  crypt   frag  retry   misc
wlan0: 0000   62.  -48.  -256        0      0      0      0      0
";
        assert_eq!(
            parse_wireless_bars(sample, &["wlan0".to_owned()]),
            Some(4)
        );
        let weak = "\
Inter-| sta-
 face | tus
wlan0: 0000   28.  -82.  -256
";
        assert_eq!(parse_wireless_bars(weak, &["wlan0".to_owned()]), Some(2));
    }

    #[test]
    fn parses_cosmic_xkb_layouts() {
        let ron = r#"
(
    rules: "",
    model: "pc105",
    layout: "us,ua,pl",
    variant: ",,",
    options: Some("grp:alt_shift_toggle"),
)
"#;
        assert_eq!(
            parse_xkb_layouts(ron),
            vec!["En".to_owned(), "Uk".to_owned(), "Pl".to_owned()]
        );
    }

    #[test]
    fn parses_single_line_cosmic_xkb_layouts() {
        let ron = r#"(rules:"",model:"pc105",layout:"us,ua",variant:",",options:Some("grp:alt_shift_toggle"))"#;
        assert_eq!(
            parse_xkb_layouts(ron),
            vec!["En".to_owned(), "Uk".to_owned()]
        );
    }

    #[test]
    fn parses_wpctl_streams_for_privacy_dots() {
        let status = "\
Audio
 ├─ Sinks:
 └─ Streams:
        45. alsa_capture.zoom               [active]
Video
 ├─ Devices:
 └─ Streams:
        58. pipewire-camera                 [active]
";
        assert_eq!(parse_wpctl_active_streams(status), (true, true));
    }

    #[test]
    fn ranks_raw_backlight_over_platform_and_firmware() {
        assert!(backlight_type_rank("raw\n") < backlight_type_rank("platform"));
        assert!(backlight_type_rank("platform") < backlight_type_rank("firmware"));
        assert!(backlight_type_rank("firmware") < backlight_type_rank("unknown"));
    }
}
