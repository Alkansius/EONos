#!/usr/bin/env bash
# Stage 02: Eon OS EON-DE Edition Layer (Modular EON Frame + EON Surface/Dock/Control/Drawer +
# EON Greeter on Alpine 3.25/musl with OpenRC + elogind + greetd + PipeWire + GNOME GTK4 apps).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

require_root "$@"

EON_DE_DIR="${EON_DE_DIR:-$(cd "${PROJECT_DIR}/../EON-DE" && pwd)}"
[ -d "$EON_DE_DIR" ] || die "EON-DE workspace not found at: ${EON_DE_DIR} (override via EON_DE_DIR=...)"

for req_bin in eon-frame eon-surface eon-dock eon-control eon-drawer eon-settings eon-phone eon-connect; do
    [ -x "${EON_DE_DIR}/build/bin/${req_bin}" ] || die \
        "Missing built EON-DE binary: ${EON_DE_DIR}/build/bin/${req_bin}. Build first in EON-DE with ./scripts/build-labwc.sh && ./scripts/build-shell.sh --release"
done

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
# 1. Install Alpine 3.25 Wayland/GTK4 Runtime, GNOME Core Apps & USB Automount
# ---------------------------------------------------------------------------
step "02.1: Installing EON-DE runtime dependencies, GNOME GTK4 apps, and USB automount stack"

# Remove conflicting desktop packages if reusing an existing rootfs
for old_pkg in \
    gdm gdm-openrc gnome-shell gnome-session gnome-control-center \
    epiphany \
    cosmic-session cosmic-greeter cosmic-greeter-openrc cosmic-comp \
    seatd seatd-openrc; do
    if chroot_exec apk info -e "$old_pkg" >/dev/null 2>&1; then
        chroot_exec apk del "$old_pkg"
    fi
done

# Pin `labwc` to 0.20.3 (matching patched EON Frame commit 873a614 / wlroots0.20)
# so future `apk upgrade` runs never pull an incompatible compositor ABI.
chroot_exec apk add --no-cache \
    'labwc~0.20.3' \
    xwayland \
    greetd \
    cage \
    gtk4.0 \
    libadwaita \
    gtk4-layer-shell \
    py3-gobject3 \
    dbus-x11 \
    openrc-settingsd \
    openrc-settingsd-openrc \
    xdg-desktop-portal \
    xdg-desktop-portal-gtk \
    xdg-desktop-portal-wlr \
    network-manager-applet \
    polkit-gnome \
    gnome-keyring \
    gnome-keyring-pam \
    xdg-user-dirs \
    xdg-utils \
    desktop-file-utils \
    openssh-client \
    wl-clipboard \
    grim \
    slurp \
    satty \
    libnotify \
    fastfetch \
    swayidle \
    wlopm \
    breeze-cursors \
    font-inter \
    font-dejavu \
    adwaita-icon-theme \
    ca-certificates \
    nautilus \
    ptyxis \
    chromium \
    gnome-text-editor \
    gnome-calendar \
    gnome-clocks \
    gnome-disk-utility \
    baobab \
    file-roller \
    amberol \
    curl \
    showtime \
    loupe \
    papers \
    snapshot \
    gsettings-desktop-schemas \
    wlr-randr \
    power-profiles-daemon \
    accountsservice \
    gst-plugins-good \
    gst-plugins-bad \
    gst-plugins-ugly \
    gst-libav \
    flatpak \
    gnome-software \
    gnome-software-plugin-flatpak \
    udisks2 \
    udiskie \
    gvfs \
    gvfs-fuse \
    gvfs-mtp \
    gvfs-gphoto2 \
    gvfs-afc \
    gvfs-smb \
    ntfs-3g \
    exfatprogs \
    dosfstools \
    e2fsprogs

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
# 2. Install Modular EON-DE Binaries, EON-Dark Theme & EON Greeter
# ---------------------------------------------------------------------------
step "02.2: Installing EON Frame, modular EON shell binaries, EON-Dark theme, and EON Greeter"

mkdir -p \
    "${ROOTFS}/usr/bin" \
    "${ROOTFS}/usr/libexec" \
    "${ROOTFS}/usr/share/themes/EON-Dark/labwc" \
    "${ROOTFS}/usr/share/eon-greeter" \
    "${ROOTFS}/usr/share/wayland-sessions" \
    "${ROOTFS}/etc/greetd" \
    "${ROOTFS}/etc/pam.d" \
    "${ROOTFS}/etc/init.d" \
    "${ROOTFS}/etc/conf.d"

# Patched EON Frame compositor (replaces stock /usr/bin/labwc with symlink -> eon-frame)
install -m 0755 "${EON_DE_DIR}/build/bin/labwc" "${ROOTFS}/usr/bin/eon-frame"
ln -sfn eon-frame "${ROOTFS}/usr/bin/labwc"

# Modular Rust/GTK4 desktop daemons & native Settings / Phone apps
for mod in eon-surface eon-dock eon-control eon-drawer eon-settings eon-phone eon-connect; do
    install -m 0755 "${EON_DE_DIR}/build/bin/${mod}" "${ROOTFS}/usr/bin/${mod}"
done
mkdir -p "${ROOTFS}/usr/share/applications" "${ROOTFS}/usr/share/icons/hicolor/scalable/apps"
install -m 0644 "${EON_DE_DIR}/share/applications/org.eonos.Settings.desktop" \
    "${ROOTFS}/usr/share/applications/org.eonos.Settings.desktop"
install -m 0644 "${EON_DE_DIR}/share/applications/org.eonos.Phone.desktop" \
    "${ROOTFS}/usr/share/applications/org.eonos.Phone.desktop"
install -m 0644 "${EON_DE_DIR}/share/applications/org.eonos.Screenshot.desktop" \
    "${ROOTFS}/usr/share/applications/org.eonos.Screenshot.desktop"
install -m 0644 "${EON_DE_DIR}/share/applications/org.eonos.Update.desktop" \
    "${ROOTFS}/usr/share/applications/org.eonos.Update.desktop"
install -m 0755 "${EON_DE_DIR}/scripts/eon-screenshot" \
    "${ROOTFS}/usr/bin/eon-screenshot"
install -m 0755 "${EON_DE_DIR}/scripts/eon-idle-apply" \
    "${ROOTFS}/usr/bin/eon-idle-apply"
install -m 0755 "${EON_DE_DIR}/scripts/eon-auto-scale" \
    "${ROOTFS}/usr/bin/eon-auto-scale"
install -m 0755 "${SCRIPT_DIR}/eon-update.sh" \
    "${ROOTFS}/usr/bin/eon-update"
for svg_icon in "${EON_DE_DIR}/share/icons/hicolor/scalable/apps/"*.svg; do
    [ -f "$svg_icon" ] || continue
    install -m 0644 "$svg_icon" \
        "${ROOTFS}/usr/share/icons/hicolor/scalable/apps/$(basename "$svg_icon")"
done
chroot_exec gtk4-update-icon-cache -q -t -f /usr/share/icons/hicolor 2>/dev/null || true

# Install EON Shell Obsidian overview video for Settings -> System (About This Device)
if [ -f "${EON_DE_DIR}/assets/eon-shell-overview.mp4" ]; then
    mkdir -p "${ROOTFS}/usr/share/eon/videos"
    install -m 0644 "${EON_DE_DIR}/assets/eon-shell-overview.mp4" \
        "${ROOTFS}/usr/share/eon/videos/eon-shell-overview.mp4"
fi

# Install EON Music (custom Amberol fork with artist background imagery & offline cache)
if [ -x "${EON_DE_DIR}/build/bin/eon-music" ] && [ -f "${EON_DE_DIR}/build/share/amberol/amberol.gresource" ]; then
    install -m 0755 "${EON_DE_DIR}/build/bin/eon-music" "${ROOTFS}/usr/bin/eon-music"
    ln -sfn eon-music "${ROOTFS}/usr/bin/amberol"
    mkdir -p "${ROOTFS}/usr/share/amberol"
    install -m 0644 "${EON_DE_DIR}/build/share/amberol/amberol.gresource" \
        "${ROOTFS}/usr/share/amberol/amberol.gresource"
fi

# Install EON-DE Chromium defaults (Native Wayland, VA-API hardware decode, PipeWire, EON Frame SSD, no clutter)
if [ -d "${ROOTFS}/etc/chromium" ] || command -v chromium >/dev/null 2>&1 || [ -x "${ROOTFS}/usr/bin/chromium" ]; then
    mkdir -p "${ROOTFS}/etc/chromium/policies/managed"
    install -m 0644 "${EON_DE_DIR}/config/chromium/chromium.conf" \
        "${ROOTFS}/etc/chromium/chromium.conf"
    install -m 0644 "${EON_DE_DIR}/config/chromium/policies.json" \
        "${ROOTFS}/etc/chromium/policies/managed/eon-de.json"
fi

# EON-Dark labwc theme (16px slim top bar, floating corner buttons, split-screen glows)
cp -a "${EON_DE_DIR}/share/themes/EON-Dark/labwc/." "${ROOTFS}/usr/share/themes/EON-Dark/labwc/"
chmod 0644 "${ROOTFS}/usr/share/themes/EON-Dark/labwc/"*

# EON Greeter, session wrapper & lock-screen trigger
install -m 0755 "${EON_DE_DIR}/greeter/eon-greeter" "${ROOTFS}/usr/libexec/eon-greeter"
install -m 0644 "${EON_DE_DIR}/greeter/style.css" "${ROOTFS}/usr/share/eon-greeter/style.css"
install -m 0755 "${EON_DE_DIR}/scripts/eon-greeter-start" "${ROOTFS}/usr/libexec/eon-greeter-start"
install -m 0755 "${EON_DE_DIR}/scripts/eon-start-de" "${ROOTFS}/usr/libexec/eon-start-de"
install -m 0755 "${EON_DE_DIR}/scripts/eon-lock-screen" "${ROOTFS}/usr/bin/eon-lock-screen"
ln -sfn /usr/bin/eon-lock-screen "${ROOTFS}/usr/libexec/eon-lock-screen"
install -m 0644 "${EON_DE_DIR}/share/wayland-sessions/eon-de.desktop" "${ROOTFS}/usr/share/wayland-sessions/eon-de.desktop"

# Dedicated unprivileged eon-greeter user + greetd + PAM + OpenRC
if ! chroot_exec id -u eon-greeter >/dev/null 2>&1; then
    chroot_exec adduser -D -H -h /var/lib/eon-greeter -s /sbin/nologin eon-greeter
fi
chroot_exec usermod -a -G video,input eon-greeter
if chroot_exec getent group render >/dev/null 2>&1; then
    chroot_exec usermod -a -G render eon-greeter
fi
mkdir -p "${ROOTFS}/var/lib/eon-greeter"
chroot_exec chown -R eon-greeter:eon-greeter /var/lib/eon-greeter

install -m 0644 "${EON_DE_DIR}/config/greetd/eon-greeter.toml" "${ROOTFS}/etc/greetd/eon-greeter.toml"
install -m 0644 "${EON_DE_DIR}/config/pam.d/eon-greeter" "${ROOTFS}/etc/pam.d/eon-greeter"
install -m 0755 "${EON_DE_DIR}/config/openrc/eon-greeter" "${ROOTFS}/etc/init.d/eon-greeter"

cat > "${ROOTFS}/etc/conf.d/eon-greeter" <<'EOF'
# EON-DE Greeter (greetd): strict OpenRC ordering & fast cgroup teardown.
rc_need="dbus elogind polkit udev"
rc_after="plymouth-quit"
rc_cgroup_cleanup="YES"
rc_timeout_stopsec="5"
export LIBSEAT_BACKEND="logind"
EOF
chmod 0644 "${ROOTFS}/etc/conf.d/eon-greeter"

del_rc_service gdm
del_rc_service greetd
del_rc_service seatd
del_rc_service cosmic-greeter
del_rc_service cosmic-greeter-daemon

add_rc_service openrc-settingsd default
add_rc_service eon-greeter default
add_rc_service crond default

# Remove legacy hourly / network-dispatcher auto-updaters and install a monthly update notification check
# (active only on disk-installed systems). Full updates run on demand via Settings → Update System or `eon-update`.
rm -f "${ROOTFS}/etc/periodic/hourly/eon-ota-sync" "${ROOTFS}/etc/NetworkManager/dispatcher.d/90-eon-ota"
mkdir -p "${ROOTFS}/etc/periodic/monthly" "${ROOTFS}/var/lib/eon-update"
cat > "${ROOTFS}/etc/periodic/monthly/eon-ota-check" <<'EOF'
#!/bin/sh
[ -x /usr/bin/eon-update ] || exit 0
exec /usr/bin/eon-update --notify-if-available
EOF
chmod 0755 "${ROOTFS}/etc/periodic/monthly/eon-ota-check"

# Seed initial OTA commit state so installed systems know their exact ISO baseline.
_eon_os_sha="$(git -C "${PROJECT_DIR}" rev-parse HEAD 2>/dev/null || true)"
_eon_shell_sha="$(git -C "${EON_DE_DIR}" rev-parse HEAD 2>/dev/null || true)"
_eon_connect_sha="$(git -C "${PROJECT_DIR}/../EON-connect" rev-parse HEAD 2>/dev/null || true)"
_eon_music_sha="$(git -C "${PROJECT_DIR}/../EON-music" rev-parse HEAD 2>/dev/null || true)"
cat > "${ROOTFS}/var/lib/eon-update/state" <<EOF
EON_REPO_SHA='${_eon_os_sha}'
EON_SHELL_SHA='${_eon_shell_sha}'
EON_CONNECT_SHA='${_eon_connect_sha}'
EON_MUSIC_SHA='${_eon_music_sha}'
EON_LAST_SYNC='$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || echo initial)'
EOF
chmod 0644 "${ROOTFS}/var/lib/eon-update/state"

# ---------------------------------------------------------------------------
# 3. Wallpapers & Default EON-DE User Configuration (/etc/skel & /home/eon)
# ---------------------------------------------------------------------------
step "02.3: Installing Eon OS wallpapers and default EON-DE configurations"

mkdir -p "${ROOTFS}/usr/share/backgrounds/eon" "${ROOTFS}/usr/share/backgrounds/eon-os" "${ROOTFS}/usr/share/gnome-background-properties"
cp -a "${PROJECT_DIR}/wallpapers/." "${ROOTFS}/usr/share/backgrounds/eon/"
if [ -f "${ROOTFS}/usr/share/backgrounds/eon/1.png" ]; then
    ln -sfn /usr/share/backgrounds/eon/1.png "${ROOTFS}/usr/share/backgrounds/eon-os/default.png"
    ln -sfn /usr/share/backgrounds/eon/1.png "${ROOTFS}/usr/share/backgrounds/eon-os/1.png"
elif [ -f "${EON_DE_DIR}/assets/wallpapers/default.png" ]; then
    install -m 0644 "${EON_DE_DIR}/assets/wallpapers/default.png" "${ROOTFS}/usr/share/backgrounds/eon-os/default.png"
fi

# Register Eon OS wallpapers inside GNOME Settings -> Appearance
{
    printf '<?xml version="1.0" encoding="UTF-8"?>\n'
    printf '<!DOCTYPE wallpapers SYSTEM "gnome-wp-list.dtd">\n'
    printf '<wallpapers>\n'
    for wp in "${ROOTFS}/usr/share/backgrounds/eon/"*; do
        [ -f "$wp" ] || continue
        wp_base="$(basename "$wp")"
        wp_name="${wp_base%.*}"
        printf '  <wallpaper deleted="false">\n'
        printf '    <name>Eon OS %s</name>\n' "$wp_name"
        printf '    <filename>/usr/share/backgrounds/eon/%s</filename>\n' "$wp_base"
        printf '    <filename-dark>/usr/share/backgrounds/eon/%s</filename-dark>\n' "$wp_base"
        printf '    <options>zoom</options>\n'
        printf '  </wallpaper>\n'
    done
    printf '</wallpapers>\n'
} > "${ROOTFS}/usr/share/gnome-background-properties/eon-os.xml"
chmod 0644 "${ROOTFS}/usr/share/gnome-background-properties/eon-os.xml"

seed_eon_config() {
    local cfg_root="$1"
    mkdir -p \
        "${cfg_root}/labwc" \
        "${cfg_root}/gtk-3.0" \
        "${cfg_root}/gtk-4.0" \
        "${cfg_root}/xdg-desktop-portal" \
        "${cfg_root}/eon-de"

    install -m 0644 "${EON_DE_DIR}/config/labwc/rc.xml" "${cfg_root}/labwc/rc.xml"
    install -m 0755 "${EON_DE_DIR}/config/labwc/autostart" "${cfg_root}/labwc/autostart"
    install -m 0644 "${EON_DE_DIR}/config/labwc/themerc-override" "${cfg_root}/labwc/themerc-override"
    install -m 0644 "${EON_DE_DIR}/config/gtk-3.0/settings.ini" "${cfg_root}/gtk-3.0/settings.ini"
    install -m 0644 "${EON_DE_DIR}/config/gtk-3.0/gtk.css" "${cfg_root}/gtk-3.0/gtk.css"
    [ -f "${EON_DE_DIR}/config/gtk-3.0/window-mode.css" ] && install -m 0644 "${EON_DE_DIR}/config/gtk-3.0/window-mode.css" "${cfg_root}/gtk-3.0/window-mode.css"
    install -m 0644 "${EON_DE_DIR}/config/gtk-4.0/settings.ini" "${cfg_root}/gtk-4.0/settings.ini"
    install -m 0644 "${EON_DE_DIR}/config/gtk-4.0/gtk.css" "${cfg_root}/gtk-4.0/gtk.css"
    [ -f "${EON_DE_DIR}/config/gtk-4.0/window-mode.css" ] && install -m 0644 "${EON_DE_DIR}/config/gtk-4.0/window-mode.css" "${cfg_root}/gtk-4.0/window-mode.css"
    install -m 0644 "${EON_DE_DIR}/config/gtk-4.0/accent.css" "${cfg_root}/gtk-4.0/accent.css"
    install -m 0644 "${EON_DE_DIR}/config/xdg-desktop-portal/portals.conf" "${cfg_root}/xdg-desktop-portal/portals.conf"
    install -m 0644 "${EON_DE_DIR}/config/eon-de/dock-pins.conf" "${cfg_root}/eon-de/dock-pins.conf"
    install -m 0644 "${EON_DE_DIR}/config/mimeapps.list" "${cfg_root}/mimeapps.list"
}

seed_eon_config "${ROOTFS}/etc/skel/.config"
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
touch "${ROOTFS}/etc/skel/.hushlogin"

if [ -d "${ROOTFS}/home/eon" ]; then
    seed_eon_config "${ROOTFS}/home/eon/.config"
    cp "${ROOTFS}/etc/skel/.config/user-dirs.dirs" "${ROOTFS}/home/eon/.config/user-dirs.dirs"
    touch "${ROOTFS}/home/eon/.hushlogin"
    chroot_exec chown -R eon:eon /home/eon/.config /home/eon/.hushlogin
    chroot_exec su -s /bin/sh eon -c 'HOME=/home/eon xdg-user-dirs-update' >/dev/null 2>&1 || true
fi

# Install system-wide XDG Desktop Portal preferences for EON-DE
mkdir -p "${ROOTFS}/usr/share/xdg-desktop-portal" "${ROOTFS}/etc/wireplumber/wireplumber.conf.d"
install -m 0644 "${EON_DE_DIR}/config/xdg-desktop-portal/portals.conf" "${ROOTFS}/usr/share/xdg-desktop-portal/eon-de-portals.conf"
install -m 0644 "${EON_DE_DIR}/config/xdg-desktop-portal/portals.conf" "${ROOTFS}/usr/share/xdg-desktop-portal/portals.conf"
install -m 0644 "${EON_DE_DIR}/config/wireplumber/wireplumber.conf.d/51-eon-bluetooth-hfp.conf" \
    "${ROOTFS}/etc/wireplumber/wireplumber.conf.d/51-eon-bluetooth-hfp.conf"

# Ensure system-wide Wayland/GTK environment defaults (never set GTK_THEME — it breaks Libadwaita!)
touch "${ROOTFS}/etc/environment"
sed -i '/^GTK_THEME=/d' "${ROOTFS}/etc/environment"
for kv in \
    'XDG_SESSION_TYPE=wayland' \
    'XDG_CURRENT_DESKTOP=EON-DE:wlroots' \
    'MOZ_ENABLE_WAYLAND=1' \
    'XCURSOR_THEME=breeze_cursors' \
    'XCURSOR_SIZE=20' \
    'LIBSEAT_BACKEND=logind'; do
    key="${kv%%=*}"
    if grep -q "^${key}=" "${ROOTFS}/etc/environment"; then
        sed -i "s|^${key}=.*|${kv}|" "${ROOTFS}/etc/environment"
    else
        printf '%s\n' "$kv" >> "${ROOTFS}/etc/environment"
    fi
done

# ---------------------------------------------------------------------------
# 4. Install Eon OS Graphical Installer & OS Identity
# ---------------------------------------------------------------------------
step "02.4: Installing Eon OS graphical installer and configuring /etc/os-release"

INSTALLER_SRC="${PROJECT_DIR}/installer"
if [ -d "$INSTALLER_SRC" ]; then
    mkdir -p \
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
fi

# Configure Flathub remote for GNOME Software (Store) and expose GTK CSS overrides to Flatpaks
if chroot_exec command -v flatpak >/dev/null 2>&1; then
    chroot_exec flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo >/dev/null 2>&1 || true
    chroot_exec flatpak override --system --filesystem=xdg-config/gtk-4.0:ro --filesystem=xdg-config/gtk-3.0:ro >/dev/null 2>&1 || true
fi

# Rename standard GNOME apps to clean native EON-DE names (Terminal, Files, Browser, Store, etc.)
if [ -f "${EON_DE_DIR}/scripts/debrand-apps.py" ] && command -v python3 >/dev/null 2>&1; then
    python3 "${EON_DE_DIR}/scripts/debrand-apps.py" \
        "${ROOTFS}/usr/share/applications" \
        "${ROOTFS}/usr/share/applications"
fi

if chroot_exec command -v update-desktop-database >/dev/null 2>&1; then
    chroot_exec update-desktop-database /usr/share/applications || true
fi
chroot_exec gtk-update-icon-cache -f -t /usr/share/icons/hicolor || true

for ff_cfg in "${ROOTFS}/etc/xdg/fastfetch/config.jsonc" "${ROOTFS}/etc/fastfetch/config.jsonc"; do
    [ -f "$ff_cfg" ] || continue
    sed -i 's|^[[:space:]]*"de",[[:space:]]*$|    {"type": "de", "format": "EON Shell"},|' "$ff_cfg"
    sed -i 's|^[[:space:]]*"wm",[[:space:]]*$|    {"type": "wm", "format": "EON Frame (Wayland)"},|' "$ff_cfg"
done

rm -f "${ROOTFS}/etc/os-release"
cat > "${ROOTFS}/etc/os-release" <<'EOF'
NAME="EON OS"
PRETTY_NAME="EON OS 3.0 (Cyan)"
ID=eon
ID_LIKE=alpine
VERSION="3.0 (Cyan)"
VERSION_ID=3.0
VERSION_CODENAME=cyan
VARIANT="EON Shell"
VARIANT_ID=eon-shell
HOME_URL="https://github.com/Alkansius/EONos"
LOGO=eon-os-logo
EOF
chmod 0644 "${ROOTFS}/etc/os-release"

log "Stage 02 (EON-DE edition) complete."
