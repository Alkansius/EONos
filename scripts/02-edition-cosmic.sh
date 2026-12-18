#!/usr/bin/env bash
# Stage 02: Eon OS COSMIC Edition Layer (COSMIC 1.12 on Alpine 3.25/musl,
# OpenRC + elogind + cosmic-greeter integration, PipeWire/XDG session wrapper,
# Eon OS Obsidian+Cyan RON presets, custom wallpapers, GTK4 installer).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

require_root "$@"

add_rc_service() {
    local svc="$1"
    local runlevel="$2"
    if [ -x "${ROOTFS}/etc/init.d/${svc}" ]; then
        chroot_exec rc-update add "$svc" "$runlevel" >/dev/null 2>&1 || chroot_exec rc-update add "$svc" "$runlevel"
    else
        warn "OpenRC service '${svc}' not present in /etc/init.d; skipping runlevel '${runlevel}'"
    fi
}

del_rc_service() {
    local svc="$1"
    local rl
    for rl in sysinit boot default shutdown nonetwork; do
        chroot_exec rc-update del "$svc" "$rl" >/dev/null 2>&1 || true
    done
}

# ---------------------------------------------------------------------------
# 1. Install COSMIC 1.12 Core, OpenRC Integrations, Peripherals & GTK4 Stack
# ---------------------------------------------------------------------------
step "02.1: Installing COSMIC 1.12 desktop, OpenRC helpers, storage/MTP, and GTK4 installer runtime"

# Clean up legacy GNOME/seatd packages if reusing an earlier rootfs.
for old_pkg in \
    gdm gdm-openrc gnome-shell gnome-session gnome-control-center \
    xdg-desktop-portal-gnome gnome-tweaks gnome-software-plugin-flatpak \
    gnome-software gnome-font-viewer gnome-characters nautilus \
    gnome-terminal gnome-console gnome-text-editor papers resources \
    gnome-clocks gnome-calculator totem showtime gnome-music decibels \
    rhythmbox loupe eog snapshot simple-scan yelp gnome-calendar \
    gnome-contacts gnome-maps gnome-weather geary baobab \
    seatd seatd-openrc; do
    if chroot_exec apk info -e "$old_pkg" >/dev/null 2>&1; then
        chroot_exec apk del "$old_pkg"
    fi
done

chroot_exec apk add --no-cache \
    cage \
    gtk4-layer-shell \
    cosmic-session \
    cosmic-greeter \
    cosmic-greeter-openrc \
    xdg-desktop-portal-cosmic \
    cosmic-term \
    cosmic-files \
    cosmic-store \
    cosmic-edit \
    cosmic-monitor \
    cosmic-viewer \
    cosmic-player \
    openrc-settingsd \
    openrc-settingsd-openrc \
    udisks2 \
    gvfs \
    gvfs-fuse \
    gvfs-mtp \
    gvfs-smb \
    xdg-user-dirs \
    xdg-utils \
    desktop-file-utils \
    breeze-cursors \
    gtk4.0 \
    libadwaita

# Enforce strict minimalism & prevent GNOME/browser/initial-setup bloat from entering the ISO.
FORBIDDEN_PKGS=(
    chromium firefox epiphany
    gnome gnome-shell gnome-session gnome-control-center gdm gnome-apps-extra
    gnome-software gnome-font-viewer gnome-characters
    gnome-clocks gnome-calculator gnome-text-editor
    nautilus gnome-terminal gnome-console papers resources
    totem showtime gnome-music decibels rhythmbox
    loupe eog snapshot simple-scan yelp
    gnome-calendar gnome-contacts gnome-maps gnome-weather geary baobab
    cosmic-initial-setup
)

for pkg in "${FORBIDDEN_PKGS[@]}"; do
    if chroot_exec apk info -e "$pkg" >/dev/null 2>&1; then
        die "Forbidden desktop/browser package detected in rootfs: ${pkg}"
    fi
done

# Keep only English and the 14 supported European/Eurasian locale trees to keep the ISO lean.
if [ -d "${ROOTFS}/usr/share/locale" ]; then
    for loc_dir in "${ROOTFS}/usr/share/locale"/*; do
        [ -d "$loc_dir" ] || continue
        loc_name="$(basename "$loc_dir")"
        case "$loc_name" in
            C|en|en_*|uk|uk_*|pl|pl_*|cs|cs_*|de|de_*|fr|fr_*|nl|nl_*|nb|nb_*|nn|nn_*|no|no_*|sv|sv_*|fi|fi_*|ro|ro_*|mo|mo_*|hu|hu_*|ka|ka_*|hy|hy_*|kk|kk_*)
                ;;
            *)
                rm -rf "$loc_dir"
                ;;
        esac
    done
fi

# ---------------------------------------------------------------------------
# 2. Configure OpenRC Services (cosmic-greeter, elogind, openrc-settingsd)
# ---------------------------------------------------------------------------
step "02.2: Configuring COSMIC Greeter (greetd) with elogind and openrc-settingsd"

del_rc_service gdm
del_rc_service greetd
del_rc_service seatd

GREETER_DAEMON_INIT="${ROOTFS}/etc/init.d/cosmic-greeter-daemon"
GREETER_INIT="${ROOTFS}/etc/init.d/cosmic-greeter"
[ -f "$GREETER_DAEMON_INIT" ] || die "Missing OpenRC init script: ${GREETER_DAEMON_INIT}"
[ -f "$GREETER_INIT" ] || die "Missing OpenRC init script: ${GREETER_INIT}"

cat > "$GREETER_DAEMON_INIT" <<'EOF'
#!/sbin/openrc-run

supervisor=supervise-daemon

name="Greeter Daemon"
description="COSMIC Greeter Daemon"

command=/usr/bin/cosmic-greeter-daemon
output_log="/run/cosmic-greeter/daemon.log"
error_log="/run/cosmic-greeter/daemon.log"

depend() {
	need dbus
	need elogind
}

start_pre() {
	checkpath -d -m 0750 -o cosmic-greeter:cosmic-greeter /var/lib/cosmic-greeter
	checkpath -d -m 0755 -o cosmic-greeter:cosmic-greeter /run/cosmic-greeter
	if [ -x /usr/libexec/eon-seed-greeter-bg ]; then
		/usr/libexec/eon-seed-greeter-bg >/dev/null 2>&1 || true
	fi
}
EOF
chmod 0755 "$GREETER_DAEMON_INIT"

cat > "$GREETER_INIT" <<'EOF'
#!/sbin/openrc-run

supervisor=supervise-daemon

name="Greeter"
description="COSMIC Greeter"

command=/usr/sbin/greetd
command_args="--config /etc/greetd/cosmic-greeter.toml"
output_log="/run/cosmic-greeter/greetd.log"
error_log="/run/cosmic-greeter/greetd.log"

depend() {
	provide display-manager
	need cosmic-greeter-daemon
	need dbus
	need elogind
	need localmount
	after plymouth-quit
}

start_pre() {
	checkpath -d -m 0750 -o cosmic-greeter:cosmic-greeter /var/lib/cosmic-greeter
	checkpath -d -m 0755 -o cosmic-greeter:cosmic-greeter /run/cosmic-greeter
}
EOF
chmod 0755 "$GREETER_INIT"

mkdir -p "${ROOTFS}/etc/conf.d"
cat > "${ROOTFS}/etc/conf.d/cosmic-greeter-daemon" <<'EOF'
# Eon OS COSMIC Greeter Daemon: bind libseat to elogind ('logind' backend).
rc_need="dbus elogind"
rc_timeout_stopsec="5"
export LIBSEAT_BACKEND="logind"
EOF
chmod 0644 "${ROOTFS}/etc/conf.d/cosmic-greeter-daemon"

cat > "${ROOTFS}/etc/conf.d/cosmic-greeter" <<'EOF'
# Eon OS COSMIC Greeter (greetd): strict OpenRC ordering & fast cgroup teardown.
rc_need="cosmic-greeter-daemon dbus elogind polkit udev"
rc_after="plymouth-quit"
rc_cgroup_cleanup="YES"
rc_timeout_stopsec="5"
export LIBSEAT_BACKEND="logind"
EOF
chmod 0644 "${ROOTFS}/etc/conf.d/cosmic-greeter"

if chroot_exec id -u cosmic-greeter >/dev/null 2>&1; then
    chroot_exec usermod -a -G video,input cosmic-greeter
    if chroot_exec getent group render >/dev/null 2>&1; then
        chroot_exec usermod -a -G render cosmic-greeter
    fi
fi

mkdir -p "${ROOTFS}/var/lib/cosmic-greeter" "${ROOTFS}/etc/pam.d" "${ROOTFS}/etc/greetd" "${ROOTFS}/usr/libexec"
if chroot_exec id -u cosmic-greeter >/dev/null 2>&1; then
    chroot_exec chown -R cosmic-greeter:cosmic-greeter /var/lib/cosmic-greeter
fi

if [ ! -f "${ROOTFS}/etc/pam.d/cosmic-greeter" ] && [ -f "${ROOTFS}/usr/lib/pam.d/cosmic-greeter" ]; then
    cp "${ROOTFS}/usr/lib/pam.d/cosmic-greeter" "${ROOTFS}/etc/pam.d/cosmic-greeter"
fi

if [ -f "${ROOTFS}/etc/pam.d/cosmic-greeter" ]; then
    if grep -Eq '^[#[:space:]]*-?session.*pam_elogind\.so' "${ROOTFS}/etc/pam.d/cosmic-greeter"; then
        sed -i -E 's/^[#[:space:]]*(-?session[[:space:]]+.*pam_elogind\.so)/\1/' "${ROOTFS}/etc/pam.d/cosmic-greeter"
    else
        printf '\n-session optional pam_elogind.so\n' >> "${ROOTFS}/etc/pam.d/cosmic-greeter"
    fi
    chmod 0644 "${ROOTFS}/etc/pam.d/cosmic-greeter"
fi

GREETER_SRC="${PROJECT_DIR}/greeter"
[ -f "${GREETER_SRC}/eon-greeter" ] || die "Missing custom greeter entrypoint: ${GREETER_SRC}/eon-greeter"
[ -f "${GREETER_SRC}/style.css" ] || die "Missing custom greeter stylesheet: ${GREETER_SRC}/style.css"
mkdir -p "${ROOTFS}/usr/libexec" "${ROOTFS}/usr/libexec/eon-shims" "${ROOTFS}/usr/local/bin" "${ROOTFS}/usr/share/eon-greeter"
install -m 0755 "${GREETER_SRC}/eon-greeter" "${ROOTFS}/usr/libexec/eon-greeter"
install -m 0644 "${GREETER_SRC}/style.css" "${ROOTFS}/usr/share/eon-greeter/style.css"

cat > "${ROOTFS}/usr/libexec/eon-shims/cosmic-greeter" <<'EOF'
#!/bin/sh
# Eon OS session locker shim for cosmic-session: launches custom GTK4 eon-greeter
# with libgtk4-layer-shell preload (Gtk4SessionLock), falling back cleanly to upstream cosmic-greeter.
if [ -n "${GREETD_SOCK:-}" ] && [ -x /usr/libexec/eon-greeter ]; then
    exec /usr/libexec/eon-greeter "$@"
fi
LAYER_SHELL_LIB=""
for _cand in /usr/lib/libgtk4-layer-shell.so.0 /usr/lib/libgtk4-layer-shell.so; do
    if [ -r "$_cand" ]; then
        LAYER_SHELL_LIB="$_cand"
        break
    fi
done
if [ -x /usr/libexec/eon-greeter ] \
   && [ -n "$LAYER_SHELL_LIB" ] \
   && [ -r /usr/lib/girepository-1.0/Gtk4SessionLock-1.0.typelib ]; then
    export GDK_BACKEND=wayland
    export GTK_THEME="Adwaita:dark"
    export LD_PRELOAD="${LAYER_SHELL_LIB}${LD_PRELOAD:+:$LD_PRELOAD}"
    exec /usr/libexec/eon-greeter --locker "$@"
fi
exec /usr/bin/cosmic-greeter "$@"
EOF
chmod 0755 "${ROOTFS}/usr/libexec/eon-shims/cosmic-greeter"
ln -sfn /usr/libexec/eon-shims/cosmic-greeter "${ROOTFS}/usr/local/bin/cosmic-greeter"

cat > "${ROOTFS}/usr/libexec/eon-lock-screen" <<'EOF'
#!/bin/sh
# Eon OS session lock trigger (used by Super+Escape & Control Center Lock button):
# wakes resident eon-greeter --locker via SIGUSR1, or locks directly via Gtk4SessionLock,
# falling back cleanly to loginctl lock-session.
if pgrep -u "$(id -u)" -f '/usr/libexec/eon-greeter --locker' >/dev/null 2>&1; then
    pkill -USR1 -u "$(id -u)" -f '/usr/libexec/eon-greeter --locker' >/dev/null 2>&1 && exit 0
fi
LAYER_SHELL_LIB=""
for _cand in /usr/lib/libgtk4-layer-shell.so.0 /usr/lib/libgtk4-layer-shell.so; do
    if [ -r "$_cand" ]; then
        LAYER_SHELL_LIB="$_cand"
        break
    fi
done
if [ -x /usr/libexec/eon-greeter ] \
   && [ -n "$LAYER_SHELL_LIB" ] \
   && [ -r /usr/lib/girepository-1.0/Gtk4SessionLock-1.0.typelib ]; then
    export GDK_BACKEND=wayland
    export GTK_THEME="Adwaita:dark"
    export LD_PRELOAD="${LAYER_SHELL_LIB}${LD_PRELOAD:+:$LD_PRELOAD}"
    exec /usr/libexec/eon-greeter --lock-now
fi
exec loginctl lock-session
EOF
chmod 0755 "${ROOTFS}/usr/libexec/eon-lock-screen"

cat > "${ROOTFS}/usr/libexec/eon-cosmic-greeter-start" <<'EOF'
#!/bin/sh
# Eon OS Wayland greeter wrapper: launches custom GTK4 eon-greeter inside Cage
# (falling back to cosmic-comp cosmic-greeter if Cage/greeter are absent).

if [ -f /etc/environment ]; then
    set -a
    # shellcheck disable=SC1091
    . /etc/environment
    set +a
fi

export LIBSEAT_BACKEND="${LIBSEAT_BACKEND:-logind}"
export WLR_LIBINPUT_NO_DEVICES="${WLR_LIBINPUT_NO_DEVICES:-1}"
export GDK_BACKEND=wayland
export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP="${XDG_CURRENT_DESKTOP:-COSMIC}"
export XCURSOR_THEME="${XCURSOR_THEME:-breeze_cursors}"
export XCURSOR_SIZE="${XCURSOR_SIZE:-20}"
export GTK_THEME="Adwaita:dark"
export MUSL_LOCPATH="${MUSL_LOCPATH:-/usr/share/i18n/locales/musl}"
export RUST_MIN_STACK="${RUST_MIN_STACK:-8388608}"

XKB_FILE="/var/lib/cosmic-greeter/.config/cosmic/com.system76.CosmicComp/v1/xkb_config"
[ -f "$XKB_FILE" ] || XKB_FILE="/usr/share/cosmic/com.system76.CosmicComp/v1/xkb_config"
if [ -f "$XKB_FILE" ]; then
    _lay="$(sed -n 's/^[[:space:]]*layout:[[:space:]]*"\([^"]*\)".*/\1/p' "$XKB_FILE" | head -n 1)"
    _var="$(sed -n 's/^[[:space:]]*variant:[[:space:]]*"\([^"]*\)".*/\1/p' "$XKB_FILE" | head -n 1)"
    _opt="$(sed -n 's/^[[:space:]]*options:[[:space:]]*Some("\([^"]*\)").*/\1/p' "$XKB_FILE" | head -n 1)"
    [ -n "$_lay" ] && export XKB_DEFAULT_LAYOUT="$_lay"
    [ -n "$_var" ] && export XKB_DEFAULT_VARIANT="$_var"
    [ -n "$_opt" ] && export XKB_DEFAULT_OPTIONS="$_opt"
fi
export XKB_DEFAULT_LAYOUT="${XKB_DEFAULT_LAYOUT:-us,ua}"
export XKB_DEFAULT_OPTIONS="${XKB_DEFAULT_OPTIONS:-grp:alt_shift_toggle}"

if [ -z "${XDG_RUNTIME_DIR:-}" ] && [ -w /run/cosmic-greeter ]; then
    export XDG_RUNTIME_DIR="/run/cosmic-greeter"
fi

rm -rf /run/cosmic-greeter/cosmic/com.system76.CosmicSettingsDaemon/v1/* >/dev/null 2>&1 || true
[ -t 1 ] && printf '\033[2J\033[H\033[?25l' 2>/dev/null || true

if [ -x /usr/bin/cage ] && [ -x /usr/libexec/eon-greeter ]; then
    if [ -w /run/cosmic-greeter ]; then
        exec /usr/bin/cage -s -d -m last -- /usr/libexec/eon-greeter >>/run/cosmic-greeter/greeter.log 2>&1
    fi
    exec /usr/bin/cage -s -d -m last -- /usr/libexec/eon-greeter >/dev/null 2>&1
fi

if [ -w /run/cosmic-greeter ]; then
    exec /usr/bin/cosmic-comp /usr/bin/cosmic-greeter >>/run/cosmic-greeter/greeter.log 2>&1
fi
exec /usr/bin/cosmic-comp /usr/bin/cosmic-greeter >/dev/null 2>&1
EOF
chmod 0755 "${ROOTFS}/usr/libexec/eon-cosmic-greeter-start"

cat > "${ROOTFS}/etc/greetd/cosmic-greeter.toml" <<'EOF'
[terminal]
vt = "1"

[general]
service = "cosmic-greeter"

[default_session]
command = "/usr/libexec/eon-cosmic-greeter-start"
user = "cosmic-greeter"
EOF
chmod 0644 "${ROOTFS}/etc/greetd/cosmic-greeter.toml"

add_rc_service openrc-settingsd default
add_rc_service cosmic-greeter-daemon default
add_rc_service cosmic-greeter default
add_rc_service crond default

# ---------------------------------------------------------------------------
# 3. OpenRC COSMIC Session Wrapper (D-Bus + PipeWire + XDG Dirs)
# ---------------------------------------------------------------------------
step "02.3: Configuring XDG user dirs and OpenRC COSMIC session wrapper (eon-start-cosmic)"

mkdir -p "${ROOTFS}/etc/skel/.config" "${ROOTFS}/etc/skel/Desktop"
cat > "${ROOTFS}/etc/skel/.config/user-dirs.dirs" <<'EOF'
XDG_DESKTOP_DIR="$HOME/Desktop"
XDG_DOWNLOAD_DIR="$HOME/Downloads"
XDG_TEMPLATES_DIR="$HOME/Templates"
XDG_PUBLICSHARE_DIR="$HOME/Public"
XDG_DOCUMENTS_DIR="$HOME/Documents"
XDG_MUSIC_DIR="$HOME/Music"
XDG_PICTURES_DIR="$HOME/Pictures"
XDG_VIDEOS_DIR="$HOME/Videos"
EOF
chmod 0644 "${ROOTFS}/etc/skel/.config/user-dirs.dirs"

if chroot_exec id -u eon >/dev/null 2>&1; then
    mkdir -p "${ROOTFS}/home/eon/.config"
    cp "${ROOTFS}/etc/skel/.config/user-dirs.dirs" "${ROOTFS}/home/eon/.config/user-dirs.dirs"
    chroot_exec chown -R eon:eon /home/eon/.config
    chroot_exec su -s /bin/sh eon -c 'HOME=/home/eon xdg-user-dirs-update'
fi

cat > "${ROOTFS}/usr/libexec/eon-start-cosmic" <<'EOF'
#!/bin/sh
# Eon OS COSMIC session wrapper for OpenRC: keeps VT1 silent during handoff,
# starts a shared D-Bus session, initializes XDG dirs & PipeWire, then launches COSMIC.

if [ "${1:-}" != "--with-dbus" ]; then
    # Hide kernel/shell boot text & cursor on VT1 during greeter -> desktop handoff.
    [ -t 1 ] && printf '\033[2J\033[H\033[?25l' 2>/dev/null || true
    SESSION_LOG=""
    if [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -w "${XDG_RUNTIME_DIR}" ]; then
        SESSION_LOG="${XDG_RUNTIME_DIR}/eon-cosmic-session.log"
    elif [ -n "${HOME:-}" ]; then
        mkdir -p "${HOME}/.cache" >/dev/null 2>&1 || true
        [ -w "${HOME}/.cache" ] && SESSION_LOG="${HOME}/.cache/eon-cosmic-session.log"
    fi
    if [ -n "$SESSION_LOG" ]; then
        exec >"$SESSION_LOG" 2>&1
    else
        exec >/dev/null 2>&1
    fi
fi

if [ "${1:-}" = "--with-dbus" ]; then
    shift
elif [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -x /usr/bin/dbus-run-session ]; then
    exec /usr/bin/dbus-run-session -- "$0" --with-dbus "$@"
fi

export LIBSEAT_BACKEND="${LIBSEAT_BACKEND:-logind}"
export XDG_CURRENT_DESKTOP="${XDG_CURRENT_DESKTOP:-COSMIC}"
export XDG_SESSION_DESKTOP="Eon COSMIC"
export XDG_SESSION_TYPE="${XDG_SESSION_TYPE:-wayland}"
export XCURSOR_THEME="${XCURSOR_THEME:-breeze_cursors}"
export XCURSOR_SIZE="${XCURSOR_SIZE:-20}"
export MUSL_LOCPATH=/usr/share/i18n/locales/musl
export RUST_MIN_STACK="${RUST_MIN_STACK:-8388608}"

if command -v dbus-update-activation-environment >/dev/null 2>&1; then
    dbus-update-activation-environment --all >/dev/null 2>&1 || true
fi

if command -v xdg-user-dirs-update >/dev/null 2>&1; then
    xdg-user-dirs-update >/dev/null 2>&1 || true
fi

if [ -x /usr/libexec/eon-pipewire-start ]; then
    /usr/libexec/eon-pipewire-start >/dev/null 2>&1 || true
fi

if [ -d /usr/libexec/eon-shims ]; then
    export PATH="/usr/libexec/eon-shims:${PATH}"
fi

if [ -x /usr/libexec/eon-default-scale ]; then
    (/usr/libexec/eon-default-scale >/dev/null 2>&1 &)
fi

exec /usr/bin/start-cosmic "$@"
EOF
chmod 0755 "${ROOTFS}/usr/libexec/eon-start-cosmic"

[ -f "${SCRIPT_DIR}/eon-default-scale" ] || die "Missing display scale helper: ${SCRIPT_DIR}/eon-default-scale"
install -m 0755 "${SCRIPT_DIR}/eon-default-scale" "${ROOTFS}/usr/libexec/eon-default-scale"

COSMIC_DESKTOP="${ROOTFS}/usr/share/wayland-sessions/cosmic.desktop"
[ -f "$COSMIC_DESKTOP" ] || die "Missing Wayland session file: ${COSMIC_DESKTOP}"
cat > "$COSMIC_DESKTOP" <<'EOF'
[Desktop Entry]
Name=Eon COSMIC
Comment=Eon OS desktop session
Exec=/usr/libexec/eon-start-cosmic
Type=Application
DesktopNames=COSMIC
EOF
chmod 0644 "$COSMIC_DESKTOP"

# ---------------------------------------------------------------------------
# 4. Custom Wallpapers & Eon OS COSMIC RON Presets
# ---------------------------------------------------------------------------
step "02.4: Installing Eon OS wallpapers and declarative COSMIC RON presets"

rm -rf "${ROOTFS}/usr/share/backgrounds/cosmic" "${ROOTFS}/usr/share/backgrounds/eon"
mkdir -p "${ROOTFS}/usr/share/backgrounds/eon"

mapfile -t WALLPAPER_FILES < <(
    find "${PROJECT_DIR}/wallpapers" -maxdepth 1 -type f \( \
        -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.svg' \
    \) | sort
)
[ "${#WALLPAPER_FILES[@]}" -gt 0 ] || die "No wallpapers found in ${PROJECT_DIR}/wallpapers"

PRIMARY_WP=""
for src_wp in "${WALLPAPER_FILES[@]}"; do
    base_name="$(basename "$src_wp")"
    install -m 0644 "$src_wp" "${ROOTFS}/usr/share/backgrounds/eon/${base_name}"
    if [ -z "$PRIMARY_WP" ] || [ "$base_name" = "1.png" ]; then
        PRIMARY_WP="$base_name"
    fi
done

# Keep wallpapers only in /usr/share/backgrounds/eon so COSMIC Settings
# (which scans /usr/share/backgrounds recursively) does not display duplicates.

COSMIC_CFG_SRC="${PROJECT_DIR}/config/cosmic"
[ -d "$COSMIC_CFG_SRC" ] || die "Missing COSMIC preset directory: ${COSMIC_CFG_SRC}"

mkdir -p "${ROOTFS}/usr/share/cosmic" "${ROOTFS}/etc/skel/.config/cosmic"
cp -a "${COSMIC_CFG_SRC}/." "${ROOTFS}/usr/share/cosmic/"
cp -a "${COSMIC_CFG_SRC}/." "${ROOTFS}/etc/skel/.config/cosmic/"

write_bg_preset() {
    local base_dir="$1"
    local wp_path="$2"
    local ns
    for ns in \
        "com.system76.CosmicBackground" \
        "com.system76.CosmicBackground.Dark" \
        "com.system76.CosmicBackground.Light"; do
        mkdir -p "${base_dir}/${ns}/v1"
        cat > "${base_dir}/${ns}/v1/all" <<EOF
(
    output: "all",
    source: Path("${wp_path}"),
    filter_by_theme: false,
    rotation_frequency: 3600,
    transition_duration: 500,
    filter_method: Lanczos,
    scaling_mode: Zoom,
    sampling_method: Alphanumeric,
)
EOF
        chmod 0644 "${base_dir}/${ns}/v1/all"
        printf 'true\n' > "${base_dir}/${ns}/v1/same-on-all"
        chmod 0644 "${base_dir}/${ns}/v1/same-on-all"
    done
}

write_bg_state() {
    local state_cosmic_dir="$1"
    local wp_path="$2"
    local state_v1="${state_cosmic_dir}/com.system76.CosmicBackground/v1"
    mkdir -p "$state_v1"
    cat > "${state_v1}/wallpapers" <<EOF
[
    ("eDP-1", Path("${wp_path}")),
    ("eDP-2", Path("${wp_path}")),
    ("LVDS-1", Path("${wp_path}")),
    ("DSI-1", Path("${wp_path}")),
    ("HDMI-A-1", Path("${wp_path}")),
    ("HDMI-A-2", Path("${wp_path}")),
    ("HDMI-A-3", Path("${wp_path}")),
    ("HDMI-A-4", Path("${wp_path}")),
    ("DP-1", Path("${wp_path}")),
    ("DP-2", Path("${wp_path}")),
    ("DP-3", Path("${wp_path}")),
    ("DP-4", Path("${wp_path}")),
    ("DP-5", Path("${wp_path}")),
    ("DP-6", Path("${wp_path}")),
    ("VGA-1", Path("${wp_path}")),
    ("DVI-D-1", Path("${wp_path}")),
    ("DVI-I-1", Path("${wp_path}")),
    ("Virtual-1", Path("${wp_path}")),
    ("Virtual-2", Path("${wp_path}")),
    ("WL-1", Path("${wp_path}")),
]
EOF
    chmod 0644 "${state_v1}/wallpapers"
}

cat > "${ROOTFS}/usr/libexec/eon-seed-greeter-bg" <<'EOF'
#!/bin/sh
# Seed COSMIC background state for active DRM display connectors so cosmic-greeter
# renders the Eon OS wallpaper before a user logs into COSMIC for the first time.

set -eu

PRIMARY_WP=""
if [ -f /usr/share/backgrounds/eon/1.png ]; then
    PRIMARY_WP="/usr/share/backgrounds/eon/1.png"
else
    for cand in /usr/share/backgrounds/eon/*; do
        [ -f "$cand" ] || continue
        PRIMARY_WP="$cand"
        break
    done
fi
[ -n "$PRIMARY_WP" ] || exit 0

FALLBACK_CONNS="eDP-1 eDP-2 LVDS-1 DSI-1 HDMI-A-1 HDMI-A-2 HDMI-A-3 HDMI-A-4 DP-1 DP-2 DP-3 DP-4 DP-5 DP-6 VGA-1 DVI-D-1 DVI-I-1 Virtual-1 Virtual-2 WL-1"
DRM_CONNS=""
for node in /sys/class/drm/card[0-9]*-*; do
    [ -e "$node" ] || continue
    base="${node##*/}"
    conn="${base#card*-}"
    [ -n "$conn" ] || continue
    case " $DRM_CONNS " in
        *" $conn "*) ;;
        *) DRM_CONNS="${DRM_CONNS} ${conn}" ;;
    esac
done

ALL_CONNS="$DRM_CONNS"
for conn in $FALLBACK_CONNS; do
    case " $ALL_CONNS " in
        *" $conn "*) ;;
        *) ALL_CONNS="${ALL_CONNS} ${conn}" ;;
    esac
done

write_state_file() {
    local target="$1"
    local tmp="${target}.tmp.$$"
    {
        printf '[\n'
        for conn in $ALL_CONNS; do
            printf '    ("%s", Path("%s")),\n' "$conn" "$PRIMARY_WP"
        done
        printf ']\n'
    } > "$tmp"
    chmod 0644 "$tmp"
    mv -f "$tmp" "$target"
}

seed_home_state() {
    local home_dir="$1"
    local uid="$2"
    local gid="$3"
    local v1_dir="${home_dir}/.local/state/cosmic/com.system76.CosmicBackground/v1"
    local wp_file="${v1_dir}/wallpapers"
    local need_write=0

    if [ ! -s "$wp_file" ]; then
        need_write=1
    elif grep -Fq '/usr/share/backgrounds/eon/' "$wp_file" 2>/dev/null; then
        for conn in $DRM_CONNS; do
            if ! grep -Fq "\"${conn}\"" "$wp_file" 2>/dev/null; then
                need_write=1
                break
            fi
        done
    fi

    [ "$need_write" -eq 1 ] || return 0

    mkdir -p "$v1_dir"
    write_state_file "$wp_file"

    if [ -n "$uid" ] && [ -n "$gid" ]; then
        for d in \
            "${home_dir}/.local" \
            "${home_dir}/.local/state" \
            "${home_dir}/.local/state/cosmic" \
            "${home_dir}/.local/state/cosmic/com.system76.CosmicBackground" \
            "$v1_dir"; do
            [ -d "$d" ] && chown "${uid}:${gid}" "$d" 2>/dev/null || true
        done
        chown "${uid}:${gid}" "$wp_file" 2>/dev/null || true
    fi
}

seed_home_state "/etc/skel" "" ""
if [ -d /var/lib/cosmic-greeter ]; then
    if g_entry="$(grep '^cosmic-greeter:' /etc/passwd 2>/dev/null | head -n1)" && [ -n "$g_entry" ]; then
        IFS=: read -r _ _ g_uid g_gid _ _ _ <<EOF_G
$g_entry
EOF_G
        seed_home_state "/var/lib/cosmic-greeter" "$g_uid" "$g_gid"
    else
        seed_home_state "/var/lib/cosmic-greeter" "" ""
    fi
fi

while IFS=: read -r _ _ u_uid u_gid _ u_home u_shell; do
    [ -n "$u_uid" ] || continue
    case "$u_uid" in *[!0-9]*) continue ;; esac
    [ "$u_uid" -ge 1000 ] && [ "$u_uid" -lt 65000 ] || continue
    case "$u_shell" in */nologin|*/false|"") continue ;; esac
    [ -d "$u_home" ] || continue
    seed_home_state "$u_home" "$u_uid" "$u_gid"
done < /etc/passwd
EOF
chmod 0755 "${ROOTFS}/usr/libexec/eon-seed-greeter-bg"

write_bg_preset "${ROOTFS}/usr/share/cosmic" "/usr/share/backgrounds/eon/${PRIMARY_WP}"
write_bg_preset "${ROOTFS}/etc/skel/.config/cosmic" "/usr/share/backgrounds/eon/${PRIMARY_WP}"
write_bg_state "${ROOTFS}/etc/skel/.local/state/cosmic" "/usr/share/backgrounds/eon/${PRIMARY_WP}"

# Pin the Live ISO installer to the panel dock in /etc/skel (removed during disk install).
mkdir -p "${ROOTFS}/etc/skel/.config/cosmic/com.system76.CosmicAppList/v1"
cat > "${ROOTFS}/etc/skel/.config/cosmic/com.system76.CosmicAppList/v1/favorites" <<'EOF'
[
    "eon-installer",
    "com.system76.CosmicFiles",
    "com.system76.CosmicTerm",
    "com.system76.CosmicStore",
    "com.system76.CosmicSettings",
]
EOF

find "${ROOTFS}/usr/share/cosmic" "${ROOTFS}/etc/skel/.config/cosmic" -type d -exec chmod 0755 {} +
find "${ROOTFS}/usr/share/cosmic" "${ROOTFS}/etc/skel/.config/cosmic" -type f -exec chmod 0644 {} +

# Apply branding/wallpaper/input presets to cosmic-greeter state & config dirs as well.
mkdir -p "${ROOTFS}/var/lib/cosmic-greeter/.config/cosmic"
cp -a "${ROOTFS}/usr/share/cosmic/." "${ROOTFS}/var/lib/cosmic-greeter/.config/cosmic/"
rm -rf \
    "${ROOTFS}/var/lib/cosmic-greeter/.config/cosmic/com.system76.CosmicPanel" \
    "${ROOTFS}/var/lib/cosmic-greeter/.config/cosmic/com.system76.CosmicPanel.Panel" \
    "${ROOTFS}/var/lib/cosmic-greeter/.config/cosmic/com.system76.CosmicAppList"
write_bg_state "${ROOTFS}/var/lib/cosmic-greeter/.local/state/cosmic" "/usr/share/backgrounds/eon/${PRIMARY_WP}"
if chroot_exec id -u cosmic-greeter >/dev/null 2>&1; then
    chroot_exec chown -R cosmic-greeter:cosmic-greeter /var/lib/cosmic-greeter
fi

if chroot_exec id -u eon >/dev/null 2>&1; then
    rm -rf "${ROOTFS}/home/eon/.config/cosmic"
    mkdir -p "${ROOTFS}/home/eon/.config/cosmic"
    cp -a "${ROOTFS}/etc/skel/.config/cosmic/." "${ROOTFS}/home/eon/.config/cosmic/"
    write_bg_state "${ROOTFS}/home/eon/.local/state/cosmic" "/usr/share/backgrounds/eon/${PRIMARY_WP}"
    chroot_exec chown -R eon:eon /home/eon/.config /home/eon/.local
fi

# Set scalable dark cursor theme at 20 px (~17% smaller than default 24 px) across Wayland, GTK, and Xwayland.
mkdir -p "${ROOTFS}/usr/share/icons/default"
cat > "${ROOTFS}/usr/share/icons/default/index.theme" <<'EOF'
[Icon Theme]
Inherits=breeze_cursors
EOF
chmod 0644 "${ROOTFS}/usr/share/icons/default/index.theme"

# Align GTK3/GTK4 applications (and eon-installer) with Obsidian dark + Fluent + Inter + Breeze 20px cursor.
for gtk_ver in gtk-3.0 gtk-4.0; do
    mkdir -p "${ROOTFS}/etc/xdg/${gtk_ver}"
    cat > "${ROOTFS}/etc/xdg/${gtk_ver}/settings.ini" <<'EOF'
[Settings]
gtk-application-prefer-dark-theme=1
gtk-icon-theme-name=Fluent
gtk-cursor-theme-name=breeze_cursors
gtk-cursor-theme-size=20
gtk-font-name=Inter 10
EOF
    chmod 0644 "${ROOTFS}/etc/xdg/${gtk_ver}/settings.ini"
done

# ---------------------------------------------------------------------------
# 4b. Build & Install Custom Eon OS COSMIC Panel Applets (Rust / libcosmic)
# ---------------------------------------------------------------------------
step "02.4b: Building and installing Eon OS COSMIC panel applets (eon-applet-hub, eon-applet-drawer)"

APPLETS_SRC="${PROJECT_DIR}/applets"
APPS_BTN_ASSET="${PROJECT_DIR}/assets/eon-apps-button.png"
[ -d "$APPLETS_SRC" ] || die "Applets workspace not found: ${APPLETS_SRC}"
[ -f "$APPS_BTN_ASSET" ] || die "Applications button asset not found: ${APPS_BTN_ASSET}"

APPLETS_CACHE_DIR="${BUILD_DIR}/applets-bin"
CARGO_CACHE_DIR="${BUILD_DIR}/cargo-cache"
mkdir -p "$APPLETS_CACHE_DIR" "$CARGO_CACHE_DIR"

ALPINE_REL="$(cat "${ROOTFS}/etc/alpine-release" 2>/dev/null || echo '3.25')"
APPLETS_STAMP="$({
    printf 'alpine=%s\n' "$ALPINE_REL"
    find "$APPLETS_SRC" \( -path '*/target' -o -path '*/target/*' \) -prune -o -type f -print | sort | xargs -r sha256sum
    sha256sum "$APPS_BTN_ASSET"
} | sha256sum | awk '{print $1}')"

if [ -x "${APPLETS_CACHE_DIR}/eon-applet-hub" ] && \
   [ -x "${APPLETS_CACHE_DIR}/eon-applet-drawer" ] && \
   [ -f "${APPLETS_CACHE_DIR}/stamp" ] && \
   [ "$(cat "${APPLETS_CACHE_DIR}/stamp")" = "$APPLETS_STAMP" ]; then
    log "Using cached musl applet binaries (stamp=${APPLETS_STAMP:0:12})"
else
    log "Compiling eon-applet-hub and eon-applet-drawer inside Alpine 3.25 chroot (first build caches crates)..."
    chroot_exec apk add --no-cache --virtual .eon-applets-build \
        cargo rust pkgconf musl-dev libxkbcommon-dev wayland-dev dbus-dev eudev-dev expat-dev

    rm -rf "${ROOTFS}/tmp/eon-applets-build" "${ROOTFS}/tmp/eon-cargo-home"
    mkdir -p "${ROOTFS}/tmp/eon-applets-build/assets" "${ROOTFS}/tmp/eon-cargo-home"
    install -m 0644 "$APPS_BTN_ASSET" "${ROOTFS}/tmp/eon-applets-build/assets/eon-apps-button.png"
    tar -C "$APPLETS_SRC" --exclude='./target' -cf - . | tar -C "${ROOTFS}/tmp/eon-applets-build" -xf - --one-top-level=applets

    if [ -d "${CARGO_CACHE_DIR}/registry" ] || [ -d "${CARGO_CACHE_DIR}/git" ]; then
        cp -a "${CARGO_CACHE_DIR}/." "${ROOTFS}/tmp/eon-cargo-home/" || true
    fi

    chroot_exec env \
        CARGO_HOME=/tmp/eon-cargo-home \
        CARGO_NET_GIT_FETCH_WITH_CLI=true \
        cargo build --release --manifest-path /tmp/eon-applets-build/applets/Cargo.toml

    install -m 0755 "${ROOTFS}/tmp/eon-applets-build/applets/target/release/eon-applet-hub" "${APPLETS_CACHE_DIR}/eon-applet-hub"
    install -m 0755 "${ROOTFS}/tmp/eon-applets-build/applets/target/release/eon-applet-drawer" "${APPLETS_CACHE_DIR}/eon-applet-drawer"
    printf '%s\n' "$APPLETS_STAMP" > "${APPLETS_CACHE_DIR}/stamp"

    mkdir -p "$CARGO_CACHE_DIR"
    for sub in registry git; do
        if [ -d "${ROOTFS}/tmp/eon-cargo-home/${sub}" ]; then
            rm -rf "${CARGO_CACHE_DIR:?}/${sub}"
            cp -a "${ROOTFS}/tmp/eon-cargo-home/${sub}" "${CARGO_CACHE_DIR}/${sub}"
        fi
    done

    rm -rf "${ROOTFS}/tmp/eon-applets-build" "${ROOTFS}/tmp/eon-cargo-home"
    chroot_exec apk del .eon-applets-build
fi

mkdir -p \
    "${ROOTFS}/usr/bin" \
    "${ROOTFS}/usr/share/applications" \
    "${ROOTFS}/usr/share/icons/hicolor/128x128/apps"

install -m 0755 "${APPLETS_CACHE_DIR}/eon-applet-hub" "${ROOTFS}/usr/bin/eon-applet-hub"
install -m 0755 "${APPLETS_CACHE_DIR}/eon-applet-drawer" "${ROOTFS}/usr/bin/eon-applet-drawer"
install -m 0755 "${SCRIPT_DIR}/update-applets.sh" "${ROOTFS}/usr/bin/eon-update-applets"
install -m 0755 "${SCRIPT_DIR}/eon-update.sh" "${ROOTFS}/usr/bin/eon-update"
install -m 0644 "${SCRIPT_DIR}/org.eonos.Update.desktop" "${ROOTFS}/usr/share/applications/org.eonos.Update.desktop"
install -m 0644 "${APPLETS_SRC}/desktop/org.eonos.AppletHub.desktop" "${ROOTFS}/usr/share/applications/org.eonos.AppletHub.desktop"
install -m 0644 "${APPLETS_SRC}/desktop/org.eonos.AppletDrawer.desktop" "${ROOTFS}/usr/share/applications/org.eonos.AppletDrawer.desktop"
install -m 0644 "$APPS_BTN_ASSET" "${ROOTFS}/usr/share/icons/hicolor/128x128/apps/org.eonos.AppletDrawer.png"

# ---------------------------------------------------------------------------
# 4c. Build & Install Patched cosmic-comp (Window Open Fade+Scale & Smooth Drag)
# ---------------------------------------------------------------------------
COMP_PATCH="${PROJECT_DIR}/patches/cosmic-comp-smooth-animations.patch"
COSMIC_COMP_TAG="epoch-1.12.0"

if [ "${SKIP_COMP_PATCH:-0}" != "1" ] && [ -f "$COMP_PATCH" ]; then
    step "02.4c: Building patched cosmic-comp (${COSMIC_COMP_TAG}) with open animations & smooth drag"

    COMP_CACHE_DIR="${BUILD_DIR}/comp-bin"
    mkdir -p "$COMP_CACHE_DIR" "$CARGO_CACHE_DIR"

    COMP_STAMP="$({
        printf 'alpine=%s\ntag=%s\n' "$ALPINE_REL" "$COSMIC_COMP_TAG"
        sha256sum "$COMP_PATCH"
    } | sha256sum | awk '{print $1}')"

    if [ -x "${COMP_CACHE_DIR}/cosmic-comp" ] && \
       [ -f "${COMP_CACHE_DIR}/stamp" ] && \
       [ "$(cat "${COMP_CACHE_DIR}/stamp")" = "$COMP_STAMP" ]; then
        log "Using cached patched cosmic-comp binary (stamp=${COMP_STAMP:0:12})"
    else
        log "Compiling patched cosmic-comp (${COSMIC_COMP_TAG}) inside Alpine 3.25 chroot (first build caches crates)..."
        chroot_exec apk add --no-cache --virtual .eon-comp-build \
            cargo rust pkgconf git patch musl-dev \
            libdisplay-info-dev mesa-dev libdrm-dev libinput-dev pixman-dev \
            libseat-dev eudev-dev libxkbcommon-dev wayland-dev dbus-dev expat-dev

        rm -rf "${ROOTFS}/tmp/eon-comp-build" "${ROOTFS}/tmp/eon-cargo-home"
        mkdir -p "${ROOTFS}/tmp/eon-comp-build" "${ROOTFS}/tmp/eon-cargo-home"
        install -m 0644 "$COMP_PATCH" "${ROOTFS}/tmp/eon-comp-build/smooth-animations.patch"

        if [ -d "${CARGO_CACHE_DIR}/registry" ] || [ -d "${CARGO_CACHE_DIR}/git" ]; then
            cp -a "${CARGO_CACHE_DIR}/." "${ROOTFS}/tmp/eon-cargo-home/" || true
        fi

        chroot_exec sh -eu -c "
            git clone --depth 1 --branch '${COSMIC_COMP_TAG}' https://github.com/pop-os/cosmic-comp.git /tmp/eon-comp-build/src
            cd /tmp/eon-comp-build/src
            patch -p1 -i /tmp/eon-comp-build/smooth-animations.patch
            CARGO_HOME=/tmp/eon-cargo-home \
            CARGO_NET_GIT_FETCH_WITH_CLI=true \
            CARGO_PROFILE_RELEASE_LTO=thin \
                cargo build --release --no-default-features --features logind
        "

        install -m 0755 "${ROOTFS}/tmp/eon-comp-build/src/target/release/cosmic-comp" "${COMP_CACHE_DIR}/cosmic-comp"
        printf '%s\n' "$COMP_STAMP" > "${COMP_CACHE_DIR}/stamp"

        mkdir -p "$CARGO_CACHE_DIR"
        for sub in registry git; do
            if [ -d "${ROOTFS}/tmp/eon-cargo-home/${sub}" ]; then
                rm -rf "${CARGO_CACHE_DIR:?}/${sub}"
                cp -a "${ROOTFS}/tmp/eon-cargo-home/${sub}" "${CARGO_CACHE_DIR}/${sub}"
            fi
        done

        rm -rf "${ROOTFS}/tmp/eon-comp-build" "${ROOTFS}/tmp/eon-cargo-home"
        chroot_exec apk del .eon-comp-build
    fi

    mkdir -p "${ROOTFS}/usr/local/bin"
    install -m 0755 "${COMP_CACHE_DIR}/cosmic-comp" "${ROOTFS}/usr/local/bin/cosmic-comp"
fi

# Install automatic background GitHub OTA updater (active only on disk-installed systems).
mkdir -p "${ROOTFS}/etc/periodic/hourly" "${ROOTFS}/etc/NetworkManager/dispatcher.d"
cat > "${ROOTFS}/etc/periodic/hourly/eon-ota-sync" <<'EOF'
#!/bin/sh
[ -x /usr/bin/eon-update ] || exit 0
exec /usr/bin/eon-update --auto
EOF
chmod 0755 "${ROOTFS}/etc/periodic/hourly/eon-ota-sync"

cat > "${ROOTFS}/etc/NetworkManager/dispatcher.d/90-eon-ota" <<'EOF'
#!/bin/sh
case "${2:-}" in
    up|connectivity-change)
        [ -x /usr/bin/eon-update ] || exit 0
        (
            sleep 5
            exec /usr/bin/eon-update --auto
        ) >/dev/null 2>&1 &
        ;;
esac
EOF
chmod 0755 "${ROOTFS}/etc/NetworkManager/dispatcher.d/90-eon-ota"

chroot_exec gtk-update-icon-cache -f -t /usr/share/icons/hicolor || true

# ---------------------------------------------------------------------------
# 5. Install Eon OS Graphical Installer (GTK4 + Libadwaita) & OS Identity
# ---------------------------------------------------------------------------
step "02.5: Installing Eon OS graphical installer and configuring /etc/os-release"

INSTALLER_SRC="${PROJECT_DIR}/installer"
[ -d "$INSTALLER_SRC" ] || die "Installer directory not found: ${INSTALLER_SRC}"

mkdir -p \
    "${ROOTFS}/usr/bin" \
    "${ROOTFS}/usr/libexec" \
    "${ROOTFS}/usr/share/eon-installer" \
    "${ROOTFS}/usr/share/polkit-1/actions" \
    "${ROOTFS}/etc/polkit-1/rules.d" \
    "${ROOTFS}/usr/share/applications" \
    "${ROOTFS}/etc/skel/Desktop"

install -m 0755 "${INSTALLER_SRC}/eon-installer" "${ROOTFS}/usr/bin/eon-installer"
install -m 0755 "${INSTALLER_SRC}/eon-install-backend" "${ROOTFS}/usr/libexec/eon-install-backend"
install -m 0644 "${INSTALLER_SRC}/style.css" "${ROOTFS}/usr/share/eon-installer/style.css"
install -m 0644 "${INSTALLER_SRC}/org.eonos.installer.policy" "${ROOTFS}/usr/share/polkit-1/actions/org.eonos.installer.policy"
install -m 0644 "${INSTALLER_SRC}/52-eon-installer.rules" "${ROOTFS}/etc/polkit-1/rules.d/52-eon-installer.rules"
install -m 0644 "${INSTALLER_SRC}/eon-installer.desktop" "${ROOTFS}/usr/share/applications/eon-installer.desktop"
install -m 0755 "${INSTALLER_SRC}/eon-installer.desktop" "${ROOTFS}/etc/skel/Desktop/eon-installer.desktop"

if [ -d "${ROOTFS}/home/eon" ]; then
    mkdir -p "${ROOTFS}/home/eon/Desktop"
    install -m 0755 "${INSTALLER_SRC}/eon-installer.desktop" "${ROOTFS}/home/eon/Desktop/eon-installer.desktop"
    chroot_exec chown -R eon:eon /home/eon/Desktop
fi

# Strip 'COSMIC' branding from user-facing app launcher names (Terminal, Files, etc.).
debrand_cosmic_desktop_files() {
    local app_dir="$1"
    python3 - "$app_dir" <<'PYEOF'
import os
import re
import sys

app_dir = sys.argv[1]
desktop_files = [
    "com.system76.CosmicTerm.desktop",
    "com.system76.CosmicFiles.desktop",
    "com.system76.CosmicStore.desktop",
    "com.system76.CosmicEdit.desktop",
    "com.system76.CosmicMonitor.desktop",
    "com.system76.CosmicViewer.desktop",
    "com.system76.CosmicPlayer.desktop",
    "com.system76.CosmicScreenshot.desktop",
    "com.system76.CosmicSettings.desktop",
]

NAME_RE = re.compile(
    r"(?:\b(?:for\s+the|for|de|di|del|n|на)\s+|\b)?"
    r"(?:COSMIC(?:-ის|in|u)?|Космик|कॉस्मिक|कास्मिक|ಕಾಸ್ಮಿಕ್)"
    r"(?:[-\s]*|$)",
    re.IGNORECASE,
)

COMMENT_RE = re.compile(
    r"(?:\s+(?:for\s+the\s+COSMIC(?:\s+desktop)?|for\s+COSMIC|für\s+den\s+COSMIC(?:\s+Desktop)?|"
    r"pour\s+le\s+bureau\s+COSMIC|dla\s+środowiska\s+COSMIC|для\s+(?:середовища|стільниці)\s+COSMIC|для\s+COSMIC))?"
    r"(?:\s*(?:COSMIC(?:-ის|in|u)?|Космик|कॉस्मिक|कास्मिक|ಕಾಸ್ಮಿಕ್))?"
    r"([.!?]?)$",
    re.IGNORECASE,
)

def clean_title(val: str) -> str:
    s = NAME_RE.sub(" ", val)
    s = re.sub(r"\s{2,}", " ", s).strip(" -:·")
    if not s:
        return val
    # Uppercase leading char only for bicameral scripts (skip unicameral Georgian Mkhedruli).
    if s[0].islower() and not ("\u10a0" <= s[0] <= "\u10ff"):
        s = s[0].upper() + s[1:]
    return s

def clean_comment(val: str) -> str:
    s = COMMENT_RE.sub(r"\1", val).strip()
    s = NAME_RE.sub(" ", s)
    s = re.sub(r"\s{2,}", " ", s).strip(" -:")
    s = re.sub(r"\s+([.!?])$", r"\1", s)
    return s or val

for name in desktop_files:
    path = os.path.join(app_dir, name)
    if not os.path.isfile(path):
        continue
    out_lines = []
    changed = False
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            raw = line.rstrip("\n")
            if "=" in raw and not raw.startswith("#"):
                k, v = raw.split("=", 1)
                base = k.split("[", 1)[0]
                if base in ("Name", "GenericName"):
                    nv = clean_title(v)
                    if nv != v:
                        raw = f"{k}={nv}"
                        changed = True
                elif base == "Comment":
                    nv = clean_comment(v)
                    if nv != v:
                        raw = f"{k}={nv}"
                        changed = True
            out_lines.append(raw + "\n")
    if changed:
        with open(path, "w", encoding="utf-8") as f:
            f.writelines(out_lines)
PYEOF
}

if command -v python3 >/dev/null 2>&1; then
    debrand_cosmic_desktop_files "${ROOTFS}/usr/share/applications"
else
    die "Host 'python3' is required to debrand COSMIC .desktop entries."
fi

if chroot_exec command -v update-desktop-database >/dev/null 2>&1; then
    chroot_exec update-desktop-database /usr/share/applications || true
fi

for ff_cfg in "${ROOTFS}/etc/xdg/fastfetch/config.jsonc" "${ROOTFS}/etc/fastfetch/config.jsonc"; do
    [ -f "$ff_cfg" ] || continue
    sed -i 's|^[[:space:]]*"de",[[:space:]]*$|    {"type": "de", "format": "Eon COSMIC"},|' "$ff_cfg"
done

rm -f "${ROOTFS}/etc/os-release"
cat > "${ROOTFS}/etc/os-release" <<'EOF'
NAME="Eon OS"
PRETTY_NAME="Eon OS"
ID=eon
ID_LIKE=alpine
VERSION_ID=1.0
VARIANT="Eon COSMIC"
VARIANT_ID=cosmic
HOME_URL="https://github.com/Alkansius/EONos"
LOGO=eon-os-logo
EOF
chmod 0644 "${ROOTFS}/etc/os-release"

log "Stage 02 (Eon COSMIC edition) complete."
