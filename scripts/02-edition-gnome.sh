#!/usr/bin/env bash
# Stage 02: Eon OS GNOME 51 Edition Layer (stripped-down GNOME desktop,
# daemon neutralization, system extensions, custom wallpapers, GDM branding).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

require_root "$@"

# ---------------------------------------------------------------------------
# 1. Install Minimal Core GNOME 51 & Approved Native Utilities
# ---------------------------------------------------------------------------
step "02.1: Installing minimal GNOME 51 core and approved native utilities"

chroot_exec apk add --no-cache \
    gnome-shell \
    gnome-session \
    gnome-control-center \
    gdm \
    gdm-openrc \
    dconf \
    xdg-user-dirs \
    xdg-user-dirs-gtk \
    gtk+3.0 \
    gvfs \
    gvfs-fuse \
    gvfs-mtp \
    gvfs-smb \
    gnome-clocks \
    gnome-calculator \
    nautilus \
    papers \
    resources \
    gnome-console \
    gnome-tweaks

# Remove GNOME Software if it was installed in an earlier rootfs build.
for old_pkg in gnome-software-plugin-flatpak gnome-software; do
    if chroot_exec apk info -e "$old_pkg" >/dev/null 2>&1; then
        chroot_exec apk del "$old_pkg"
    fi
done

# Enforce strict minimalism: fail if any excluded browser, metapackage, or bloat app is present.
FORBIDDEN_PKGS=(
    chromium firefox epiphany
    gnome gnome-apps-extra
    gnome-software gnome-font-viewer gnome-characters
    totem showtime gnome-music decibels rhythmbox
    loupe eog gnome-text-editor
    gnome-calendar gnome-contacts gnome-maps gnome-weather geary
    baobab snapshot simple-scan yelp
    gvfs-goa gvfs-afc
)

for pkg in "${FORBIDDEN_PKGS[@]}"; do
    if chroot_exec apk info -e "$pkg" >/dev/null 2>&1; then
        die "Forbidden GNOME/browser package detected in rootfs: ${pkg}"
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
# 2. XDG User Dirs (/etc/skel & eon user) and GDM OpenRC Integration
# ---------------------------------------------------------------------------
step "02.2: Configuring XDG user directories and GDM OpenRC startup"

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

# Ensure user-dirs are initialized automatically on first login even for pre-created accounts.
mkdir -p "${ROOTFS}/etc/xdg/autostart"
cat > "${ROOTFS}/etc/xdg/autostart/eon-xdg-user-dirs.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Eon XDG User Directories
Exec=/usr/bin/xdg-user-dirs-update
OnlyShowIn=GNOME;
X-GNOME-Autostart-Phase=Initialization
NoDisplay=true
EOF
chmod 0644 "${ROOTFS}/etc/xdg/autostart/eon-xdg-user-dirs.desktop"

if chroot_exec id -u eon >/dev/null 2>&1; then
    mkdir -p "${ROOTFS}/home/eon/.config"
    cp "${ROOTFS}/etc/skel/.config/user-dirs.dirs" "${ROOTFS}/home/eon/.config/user-dirs.dirs"
    chroot_exec chown -R eon:eon /home/eon/.config
    chroot_exec su -s /bin/sh eon -c 'HOME=/home/eon xdg-user-dirs-update'
fi

mkdir -p "${ROOTFS}/etc/conf.d"
cat > "${ROOTFS}/etc/conf.d/gdm" <<'EOF'
# Enforce strict OpenRC startup/shutdown ordering and fast cgroup teardown on reboot/poweroff.
rc_need="dbus elogind polkit udev"
rc_cgroup_cleanup="YES"
rc_timeout_stopsec="5"
EOF
chmod 0644 "${ROOTFS}/etc/conf.d/gdm"
chroot_exec rc-update add gdm default

# ---------------------------------------------------------------------------
# 3. Neutralize Transitive GNOME Daemons & Unneeded GSD Services
# ---------------------------------------------------------------------------
step "02.3: Masking evolution-data-server, Tracker3/LocalSearch3, and unused GSD services"

DBUS_SVC_DIR="${ROOTFS}/usr/share/dbus-1/services"
if [ -d "$DBUS_SVC_DIR" ]; then
    shopt -s nullglob
    for svc_file in \
        "${DBUS_SVC_DIR}"/org.gnome.evolution.dataserver.*.service \
        "${DBUS_SVC_DIR}"/org.freedesktop.Tracker3.*.service \
        "${DBUS_SVC_DIR}"/org.freedesktop.LocalSearch3*.service; do
        rm -f "$svc_file"
        ln -s /dev/null "$svc_file"
    done
    shopt -u nullglob
fi

rm -f "${ROOTFS}/etc/xdg/autostart/org.gnome.Software.desktop"

MASKED_AUTOSTART=(
    "localsearch-3.desktop"
    "tracker-miner-fs-3.desktop"
    "org.gnome.Evolution-alarm-notify.desktop"
    "org.gnome.SettingsDaemon.Smartcard.desktop"
    "org.gnome.SettingsDaemon.PrintNotifications.desktop"
    "org.gnome.SettingsDaemon.Wacom.desktop"
    "org.gnome.SettingsDaemon.Sharing.desktop"
    "org.gnome.SettingsDaemon.UsbProtection.desktop"
)

for desktop in "${MASKED_AUTOSTART[@]}"; do
    cat > "${ROOTFS}/etc/xdg/autostart/${desktop}" <<EOF
[Desktop Entry]
Type=Application
Name=Disabled (${desktop})
Hidden=true
X-GNOME-Autostart-enabled=false
NoDisplay=true
EOF
    chmod 0644 "${ROOTFS}/etc/xdg/autostart/${desktop}"
done

# ---------------------------------------------------------------------------
# 4. dconf Profiles & Control Center / Search Provider Configuration
# ---------------------------------------------------------------------------
step "02.4: Configuring dconf profiles and hiding Online Accounts panel"

mkdir -p "${ROOTFS}/etc/dconf/profile" "${ROOTFS}/etc/dconf/db/local.d" "${ROOTFS}/etc/dconf/db/local.d/locks" "${ROOTFS}/etc/dconf/db/gdm.d"

cat > "${ROOTFS}/etc/dconf/profile/user" <<'EOF'
user-db:user
system-db:local
EOF

cat > "${ROOTFS}/etc/dconf/profile/gdm" <<'EOF'
user-db:user
system-db:gdm
file-db:/usr/share/gdm/greeter-dconf-defaults
EOF
chmod 0644 "${ROOTFS}/etc/dconf/profile/user" "${ROOTFS}/etc/dconf/profile/gdm"

cat > "${ROOTFS}/etc/dconf/db/local.d/00-eon-gnome" <<'EOF'
[org/gnome/desktop/search-providers]
disable-external=true

[org/gnome/control-center]
whitelisted-panels=['wifi', 'network', 'bluetooth', 'display', 'sound', 'power', 'multitasking', 'background', 'appearance', 'notifications', 'search', 'applications', 'privacy', 'sharing', 'mouse', 'keyboard', 'printers', 'color', 'wacom', 'universal-access', 'system', 'region', 'datetime', 'users', 'about', 'wellbeing']

[org/gnome/desktop/notifications]
application-children=['org-gnome-extensions', 'org-gnome-shell-extensions', 'com-mattjakeman-extensionmanager']

[org/gnome/desktop/notifications/application/org-gnome-extensions]
application-id='org.gnome.Extensions.desktop'
enable=false
show-banners=false
enable-sound-alerts=false
show-in-lock-screen=false

[org/gnome/desktop/notifications/application/org-gnome-shell-extensions]
application-id='org.gnome.Shell.Extensions.desktop'
enable=false
show-banners=false
enable-sound-alerts=false
show-in-lock-screen=false

[org/gnome/desktop/notifications/application/com-mattjakeman-extensionmanager]
application-id='com.mattjakeman.ExtensionManager.desktop'
enable=false
show-banners=false
enable-sound-alerts=false
show-in-lock-screen=false
EOF
chmod 0644 "${ROOTFS}/etc/dconf/db/local.d/00-eon-gnome"

cat > "${ROOTFS}/etc/dconf/db/local.d/00-eon-session" <<'EOF'
# Disable session logout/shutdown confirmation prompt for all users.
# Note: GNOME 51 org.gnome.SessionManager has no dconf key to ignore app bus inhibitors;
# system inhibitor timeouts and process teardown are enforced in /etc/elogind/logind.conf.
[org/gnome/gnome-session]
logout-prompt=false
auto-save-session=false
EOF
chmod 0644 "${ROOTFS}/etc/dconf/db/local.d/00-eon-session"

cat > "${ROOTFS}/etc/dconf/db/local.d/locks/00-eon-session" <<'EOF'
/org/gnome/gnome-session/logout-prompt
EOF
chmod 0644 "${ROOTFS}/etc/dconf/db/local.d/locks/00-eon-session"

if [ -f "${PROJECT_DIR}/config/dconf/02-eon-dash-to-panel" ]; then
    install -m 0644 "${PROJECT_DIR}/config/dconf/02-eon-dash-to-panel" "${ROOTFS}/etc/dconf/db/local.d/02-eon-dash-to-panel"
fi
if [ -f "${PROJECT_DIR}/config/dconf/03-eon-blur-my-shell" ]; then
    install -m 0644 "${PROJECT_DIR}/config/dconf/03-eon-blur-my-shell" "${ROOTFS}/etc/dconf/db/local.d/03-eon-blur-my-shell"
fi

# ---------------------------------------------------------------------------
# 5. Install System-Wide GNOME Shell Extensions
# ---------------------------------------------------------------------------
step "02.5: Installing system-wide GNOME Shell extensions for GNOME 51"

EXT_SYS_DIR="/usr/share/gnome-shell/extensions"
mkdir -p "${ROOTFS}${EXT_SYS_DIR}"

install_ego_extension() {
    local uuid="$1"
    local tmp_json="/tmp/ego-${uuid}.json"
    local tmp_zip="/tmp/ego-${uuid}.zip"
    local version_tag=""

    if ! chroot_exec curl -fsSL "https://extensions.gnome.org/extension-info/?uuid=${uuid}" -o "$tmp_json" 2>/dev/null; then
        rm -f "${ROOTFS}${tmp_json}"
        return 1
    fi

    version_tag="$(chroot_exec jq -r '
        .shell_version_map as $m |
        if ($m["51"] // null) != null then
            $m["51"].pk
        else
            ($m | to_entries | max_by(.key | split(".") | map(tonumber? // 0)) | .value.pk)
        end
    ' "$tmp_json")"
    rm -f "${ROOTFS}${tmp_json}"

    if [ -z "$version_tag" ] || [ "$version_tag" = "null" ]; then
        return 1
    fi

    if ! chroot_exec curl -fsSL \
        "https://extensions.gnome.org/download-extension/${uuid}.shell-extension.zip?version_tag=${version_tag}" \
        -o "$tmp_zip"; then
        rm -f "${ROOTFS}${tmp_zip}"
        return 1
    fi

    rm -rf "${ROOTFS}${EXT_SYS_DIR}/${uuid}"
    mkdir -p "${ROOTFS}${EXT_SYS_DIR}/${uuid}"
    chroot_exec unzip -oq "$tmp_zip" -d "${EXT_SYS_DIR}/${uuid}"
    rm -f "${ROOTFS}${tmp_zip}"

    if [ -d "${ROOTFS}${EXT_SYS_DIR}/${uuid}/schemas" ]; then
        chroot_exec glib-compile-schemas "${EXT_SYS_DIR}/${uuid}/schemas"
    fi
    chmod -R a+rX "${ROOTFS}${EXT_SYS_DIR}/${uuid}"
    log "Installed GNOME Shell extension: ${uuid} (version_tag=${version_tag})"
    return 0
}

INSTALLED_EXTENSIONS=()
for uuid in \
    "dash-to-panel@jderose9.github.com" \
    "blur-my-shell@aunetx" \
    "ding@rastersoft.com"; do
    install_ego_extension "$uuid" || die "Failed to install GNOME extension '${uuid}'"
    INSTALLED_EXTENSIONS+=("$uuid")
done

# app-grid-tuner@tomasz.gasior.pl may not exist on extensions.gnome.org; fall back to app-grid-tuner@m-lab.
if install_ego_extension "app-grid-tuner@tomasz.gasior.pl"; then
    INSTALLED_EXTENSIONS+=("app-grid-tuner@tomasz.gasior.pl")
elif install_ego_extension "app-grid-tuner@m-lab"; then
    warn "UUID 'app-grid-tuner@tomasz.gasior.pl' unavailable on extensions.gnome.org; installed 'app-grid-tuner@m-lab' instead."
    INSTALLED_EXTENSIONS+=("app-grid-tuner@m-lab")
else
    die "Failed to install App Grid Tuner extension (tried app-grid-tuner@tomasz.gasior.pl and app-grid-tuner@m-lab)"
fi

# Built-in Eon OS fix: handle gnome-session 48 QueryEndSession/EndSession in GNOME Shell 51.
EON_SESSION_FIX_SRC="${PROJECT_DIR}/config/gnome-shell/extensions/eon-session-fix@eonos.org"
[ -d "$EON_SESSION_FIX_SRC" ] || die "Missing built-in extension: ${EON_SESSION_FIX_SRC}"
rm -rf "${ROOTFS}${EXT_SYS_DIR}/eon-session-fix@eonos.org"
cp -r "$EON_SESSION_FIX_SRC" "${ROOTFS}${EXT_SYS_DIR}/eon-session-fix@eonos.org"
chmod -R a+rX "${ROOTFS}${EXT_SYS_DIR}/eon-session-fix@eonos.org"
INSTALLED_EXTENSIONS+=("eon-session-fix@eonos.org")
log "Installed built-in GNOME Shell extension: eon-session-fix@eonos.org"

ENABLED_EXTENSIONS_LIST=""
for uuid in "${INSTALLED_EXTENSIONS[@]}"; do
    if [ -n "$ENABLED_EXTENSIONS_LIST" ]; then
        ENABLED_EXTENSIONS_LIST+=", "
    fi
    ENABLED_EXTENSIONS_LIST+="'${uuid}'"
done

# ---------------------------------------------------------------------------
# 6. Custom Wallpapers (Replace Stock GNOME Wallpapers)
# ---------------------------------------------------------------------------
step "02.6: Replacing stock GNOME wallpapers with custom Eon OS wallpapers"

rm -rf "${ROOTFS}/usr/share/backgrounds/gnome" "${ROOTFS}/usr/share/gnome-background-properties"
mkdir -p "${ROOTFS}/usr/share/backgrounds/eon" "${ROOTFS}/usr/share/gnome-background-properties"

mapfile -t WALLPAPER_FILES < <(
    find "${PROJECT_DIR}/wallpapers" -maxdepth 1 -type f \( \
        -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.svg' \
    \) | sort
)
[ "${#WALLPAPER_FILES[@]}" -gt 0 ] || die "No wallpapers found in ${PROJECT_DIR}/wallpapers"

PRIMARY_WP=""
XML_OUT="${ROOTFS}/usr/share/gnome-background-properties/eon-wallpapers.xml"
cat > "$XML_OUT" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE wallpapers SYSTEM "gnome-wp-list.dtd">
<wallpapers>
EOF

for src_wp in "${WALLPAPER_FILES[@]}"; do
    base_name="$(basename "$src_wp")"
    dst_wp="${ROOTFS}/usr/share/backgrounds/eon/${base_name}"
    install -m 0644 "$src_wp" "$dst_wp"

    if [ -z "$PRIMARY_WP" ] || [ "$base_name" = "1.png" ]; then
        PRIMARY_WP="$base_name"
    fi

    wp_title="${base_name%.*}"
    wp_title_esc="$(printf '%s' "$wp_title" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')"
    base_name_esc="$(printf '%s' "$base_name" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')"

    cat >> "$XML_OUT" <<EOF
  <wallpaper deleted="false">
    <name>Eon OS - ${wp_title_esc}</name>
    <filename>/usr/share/backgrounds/eon/${base_name_esc}</filename>
    <options>zoom</options>
    <shade_type>solid</shade_type>
    <pcolor>#000000</pcolor>
    <scolor>#000000</scolor>
  </wallpaper>
EOF
done

cat >> "$XML_OUT" <<'EOF'
</wallpapers>
EOF
chmod 0644 "$XML_OUT"

# ---------------------------------------------------------------------------
# 7. GSchema Override, GDM Branding & Schema/dconf Compilation
# ---------------------------------------------------------------------------
step "02.7: Writing GSchema overrides, configuring GDM logo, and compiling schemas/dconf"

mkdir -p "${ROOTFS}/usr/share/glib-2.0/schemas"
cat > "${ROOTFS}/usr/share/glib-2.0/schemas/99-eon-os.gschema.override" <<EOF
[org.gnome.desktop.interface]
icon-theme='Fluent'
font-name='Inter 10'
document-font-name='Inter 10'

[org.gnome.desktop.wm.preferences]
button-layout='appmenu:close'

[org.gnome.shell]
disable-extension-version-validation=true
enabled-extensions=[${ENABLED_EXTENSIONS_LIST}]

[org.gnome.mutter]
experimental-features=['variable-refresh-rate', 'autoclose-xwayland']

[org.gnome.desktop.background]
picture-uri='file:///usr/share/backgrounds/eon/${PRIMARY_WP}'
picture-uri-dark='file:///usr/share/backgrounds/eon/${PRIMARY_WP}'

[org.gnome.desktop.search-providers]
disable-external=true

[org.gnome.login-screen]
logo='/usr/share/pixmaps/eon-gdm-logo.png'
fallback-logo='/usr/share/pixmaps/eon-gdm-logo.png'

[org.gnome.SessionManager]
logout-prompt=false
EOF
chmod 0644 "${ROOTFS}/usr/share/glib-2.0/schemas/99-eon-os.gschema.override"

mkdir -p "${ROOTFS}/usr/share/pixmaps"
# GNOME Shell's loginDialog.js loads the GDM logo at native pixel size; scale 2132x456 down to 56px height.
if command -v python3 >/dev/null 2>&1 && python3 -c 'import PIL' >/dev/null 2>&1; then
    python3 - "${PROJECT_DIR}/eon-os-logo.png" "${ROOTFS}/usr/share/pixmaps/eon-gdm-logo.png" <<'PYEOF'
import sys
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGBA")
target_h = 56
target_w = max(1, round(im.width * (target_h / im.height)))
im.resize((target_w, target_h), Image.Resampling.LANCZOS).save(dst, format="PNG", optimize=True)
PYEOF
    chmod 0644 "${ROOTFS}/usr/share/pixmaps/eon-gdm-logo.png"
else
    install -m 0644 "${PROJECT_DIR}/eon-os-logo.png" "${ROOTFS}/usr/share/pixmaps/eon-gdm-logo.png"
fi

cat > "${ROOTFS}/etc/dconf/db/gdm.d/00-eon-gdm" <<'EOF'
[org/gnome/login-screen]
logo='/usr/share/pixmaps/eon-gdm-logo.png'
fallback-logo='/usr/share/pixmaps/eon-gdm-logo.png'

[org/gnome/gnome-session]
logout-prompt=false
EOF
chmod 0644 "${ROOTFS}/etc/dconf/db/gdm.d/00-eon-gdm"

# Set GDM login screen (#lockDialogGroup) background to pure black (#000000), preserving gresource byte length.
GRESOURCE_FILE="${ROOTFS}/usr/share/gnome-shell/gnome-shell-theme.gresource"
if [ -f "$GRESOURCE_FILE" ] && command -v python3 >/dev/null 2>&1; then
    python3 - "$GRESOURCE_FILE" <<'PYEOF'
import sys

path = sys.argv[1]
old = b"#lockDialogGroup {\n  background-color: #222226; }"
new = b"#lockDialogGroup {\n  background-color: #000000; }"
assert len(old) == len(new)

with open(path, "rb") as f:
    data = f.read()

if old in data:
    with open(path, "wb") as f:
        f.write(data.replace(old, new))
elif new not in data:
    raise SystemExit("Expected #lockDialogGroup CSS block not found in gnome-shell-theme.gresource")
PYEOF
fi

chroot_exec glib-compile-schemas /usr/share/glib-2.0/schemas/
chroot_exec dconf update

# ---------------------------------------------------------------------------
# 8. Install Eon OS Graphical Installer (GTK4 + Libadwaita)
# ---------------------------------------------------------------------------
step "02.8: Installing Eon OS graphical installer into Live environment"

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

# Set edition variant ("One") in /etc/os-release for System Info while keeping unified Eon OS branding.
rm -f "${ROOTFS}/etc/os-release"
cat > "${ROOTFS}/etc/os-release" <<'EOF'
NAME="Eon OS"
PRETTY_NAME="Eon OS One 1.0"
ID=eon
ID_LIKE=alpine
VERSION_ID=1.0
VARIANT="One"
VARIANT_ID=one
HOME_URL="https://github.com/Alkansius/EONos"
LOGO=eon-os-logo
EOF
chmod 0644 "${ROOTFS}/etc/os-release"

log "Stage 02 (GNOME 51 edition) complete."
