#!/bin/sh
# Eon OS System & GitHub OTA Updater.
# Syncs system configurations, scripts, icons, cursor/panel settings, and
# COSMIC panel applets (preferring verified prebuilt musl bundles from
# GitHub ota-latest prerelease), upgrades Alpine apk packages (rebuilding
# disk initramfs automatically on kernel upgrades), and updates Flatpak apps.

set -eu

REPO_SLUG="Alkansius/EONos"
REPO_URL="https://github.com/${REPO_SLUG}.git"
SHELL_REPO_SLUG="Alkansius/Eon-Shell"
SHELL_REPO_URL="https://github.com/${SHELL_REPO_SLUG}.git"
CONNECT_REPO_SLUG="Alkansius/EON-Connect"
MUSIC_REPO_SLUG="Alkansius/EON-Music"
BRANCH="main"
STATE_DIR="/var/lib/eon-update"
STATE_FILE="${STATE_DIR}/state"
LOG_FILE="/var/log/eon-update.log"
LOCK_FILE="/run/eon-update.lock"

AUTO_MODE=0
CHECK_ONLY=0
NOTIFY_ONLY=0
SKIP_APK=0
SKIP_FLATPAK=0
SKIP_APPLETS=0
SKIP_COMP=0
BUILD_COMP=0
NO_RESTART=0
FORCE=0
PAUSE_END=0
APPLETS_FROM_DIR=""

usage() {
    cat <<'EOF'
Usage: eon-update [OPTIONS]

Check for and install Eon OS updates from GitHub (configs, scripts, applets),
Alpine Linux apk repositories, and Flatpak (Flathub).

Options:
  --check                   Check for available updates without installing
  --notify-if-available     Monthly background check: notify desktop once when updates
                            exist without installing or restarting (installed systems only)
  --auto                    Background OTA mode (installed systems only, skips
                            heavy native Rust compilation if prebuilt bundle is pending)
  --applets-from-dir <DIR>  Install prebuilt musl applet binaries from DIR
  --no-apk                  Skip Alpine apk package upgrade
  --no-flatpak              Skip Flatpak application updates
  --no-applets              Skip updating eon-applet-hub / eon-applet-drawer
  --no-compositor           Skip updating patched cosmic-comp compositor
  --build-compositor        Compile patched cosmic-comp locally if prebuilt OTA bundle is unavailable
  --no-restart              Do not reload cosmic-panel after updating
  --pause                   Wait for Enter before exiting (used by desktop shortcut)
  --force                   Re-sync GitHub snapshot even if commit matches state,
                            and bypass /etc/alpine-release check
  -h, --help                Show this help message and exit
EOF
}

log() {
    msg="[eon-update] $(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo 'now') $*"
    printf '%s\n' "$msg"
    if [ "$AUTO_MODE" -eq 1 ] && [ -w "$(dirname "$LOG_FILE")" ] 2>/dev/null; then
        printf '%s\n' "$msg" >> "$LOG_FILE" 2>/dev/null || true
    fi
}

die() {
    printf '[eon-update] ERROR: %s\n' "$*" >&2
    exit 1
}

while [ $# -gt 0 ]; do
    case "$1" in
        --check)
            CHECK_ONLY=1
            shift
            ;;
        --notify-if-available)
            NOTIFY_ONLY=1
            shift
            ;;
        --auto)
            AUTO_MODE=1
            shift
            ;;
        --applets-from-dir|--from-dir)
            [ $# -ge 2 ] || die "$1 requires a directory path"
            APPLETS_FROM_DIR="$2"
            shift 2
            ;;
        --no-apk)
            SKIP_APK=1
            shift
            ;;
        --no-flatpak)
            SKIP_FLATPAK=1
            shift
            ;;
        --no-applets)
            SKIP_APPLETS=1
            shift
            ;;
        --no-compositor)
            SKIP_COMP=1
            shift
            ;;
        --build-compositor)
            BUILD_COMP=1
            shift
            ;;
        --no-restart)
            NO_RESTART=1
            shift
            ;;
        --pause)
            PAUSE_END=1
            shift
            ;;
        --force)
            FORCE=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "Unknown option: $1 (use --help for usage)"
            ;;
    esac
done

pause_if_requested() {
    if [ "$PAUSE_END" -eq 1 ]; then
        printf '\nPress Enter to close...'
        read -r _dummy || true
    fi
}

if [ "$FORCE" -ne 1 ] && [ ! -f /etc/alpine-release ]; then
    die "This updater targets installed Eon OS / Alpine Linux systems (/etc/alpine-release not found)."
fi

is_eon_shell_edition() {
    if [ -x /usr/bin/eon-frame ]; then
        return 0
    fi
    if [ -f /etc/os-release ] && grep -qs '^VARIANT_ID=eon-shell' /etc/os-release 2>/dev/null; then
        return 0
    fi
    return 1
}

is_installed_system() {
    if [ -f /etc/eon-installed ]; then
        return 0
    fi
    if [ -f /etc/alpine-release ] && [ ! -f /usr/share/applications/eon-installer.desktop ]; then
        return 0
    fi
    return 1
}

if { [ "$AUTO_MODE" -eq 1 ] || [ "$NOTIFY_ONLY" -eq 1 ]; } && [ "$FORCE" -ne 1 ]; then
    if ! is_installed_system; then
        exit 0
    fi
fi

if [ "$(id -u)" -eq 0 ]; then
    SUDO=""
elif command -v doas >/dev/null 2>&1; then
    SUDO="doas"
elif command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
else
    { [ "$CHECK_ONLY" -eq 1 ] || [ "$NOTIFY_ONLY" -eq 1 ]; } && SUDO="" || die "Root privileges required (doas or sudo)."
fi

run_priv() {
    if [ -n "$SUDO" ]; then
        "$SUDO" "$@"
    else
        "$@"
    fi
}

if [ "$CHECK_ONLY" -eq 0 ] && [ "$NOTIFY_ONLY" -eq 0 ] && [ "$FORCE" -ne 1 ] && [ "$(id -u)" -ne 0 ]; then
    set --
    [ "$AUTO_MODE" -eq 1 ] && set -- "$@" --auto
    [ "$SKIP_APK" -eq 1 ] && set -- "$@" --no-apk
    [ "$SKIP_FLATPAK" -eq 1 ] && set -- "$@" --no-flatpak
    [ "$SKIP_APPLETS" -eq 1 ] && set -- "$@" --no-applets
    [ "$SKIP_COMP" -eq 1 ] && set -- "$@" --no-compositor
    [ "$BUILD_COMP" -eq 1 ] && set -- "$@" --build-compositor
    [ "$NO_RESTART" -eq 1 ] && set -- "$@" --no-restart
    [ "$PAUSE_END" -eq 1 ] && set -- "$@" --pause
    [ -n "$APPLETS_FROM_DIR" ] && set -- "$@" --applets-from-dir "$APPLETS_FROM_DIR"
    exec "$SUDO" "$0" "$@"
fi

load_state() {
    EON_REPO_SHA=""
    EON_SHELL_SHA=""
    EON_SHELL_HASH=""
    EON_WANTED_SHELL_HASH=""
    EON_CONNECT_SHA=""
    EON_CONNECT_HASH=""
    EON_MUSIC_SHA=""
    EON_MUSIC_HASH=""
    EON_APPLETS_HASH=""
    EON_WANTED_APPLETS_HASH=""
    EON_COMP_HASH=""
    EON_WANTED_COMP_HASH=""
    EON_CONFIG_HASH=""
    if [ -f "$STATE_FILE" ]; then
        # shellcheck disable=SC1090
        . "$STATE_FILE" 2>/dev/null || true
    fi
}

save_state() {
    mkdir -p "$STATE_DIR"
    cat > "${STATE_FILE}.tmp" <<EOF
EON_REPO_SHA='${EON_REPO_SHA}'
EON_SHELL_SHA='${EON_SHELL_SHA}'
EON_SHELL_HASH='${EON_SHELL_HASH}'
EON_WANTED_SHELL_HASH='${EON_WANTED_SHELL_HASH}'
EON_CONNECT_SHA='${EON_CONNECT_SHA}'
EON_CONNECT_HASH='${EON_CONNECT_HASH}'
EON_MUSIC_SHA='${EON_MUSIC_SHA}'
EON_MUSIC_HASH='${EON_MUSIC_HASH}'
EON_APPLETS_HASH='${EON_APPLETS_HASH}'
EON_WANTED_APPLETS_HASH='${EON_WANTED_APPLETS_HASH}'
EON_COMP_HASH='${EON_COMP_HASH}'
EON_WANTED_COMP_HASH='${EON_WANTED_COMP_HASH}'
EON_CONFIG_HASH='${EON_CONFIG_HASH}'
EON_LAST_SYNC='$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || echo unknown)'
EOF
    chmod 0644 "${STATE_FILE}.tmp"
    mv "${STATE_FILE}.tmp" "$STATE_FILE"
}

fetch_repo_sha() {
    slug="$1"
    url="https://github.com/${slug}.git"
    sha=""
    if command -v curl >/dev/null 2>&1; then
        sha="$(curl -fsSL --connect-timeout 6 --max-time 15 \
            -H 'Accept: application/vnd.github.sha' \
            -H 'User-Agent: eon-update' \
            "https://api.github.com/repos/${slug}/commits/${BRANCH}" 2>/dev/null | tr -dc '0-9a-fA-F' | cut -c1-40 || true)"
    fi
    if [ "${#sha}" -ne 40 ] && command -v git >/dev/null 2>&1; then
        sha="$(git ls-remote "$url" "refs/heads/${BRANCH}" 2>/dev/null | awk 'NR==1{print $1}' | cut -c1-40 || true)"
    fi
    if [ "${#sha}" -eq 40 ]; then
        printf '%s\n' "$sha"
        return 0
    fi
    return 1
}

fetch_remote_sha() {
    fetch_repo_sha "$REPO_SLUG"
}

check_not_glibc_binary() {
    bin_path="$1"
    if LC_ALL=C tr -cd '\n -~' < "$bin_path" | grep -Fq 'ld-linux-x86-64.so.2'; then
        return 1
    fi
    return 0
}

compute_applets_hash() {
    root_dir="$1"
    if [ -d "${root_dir}/applets" ] && [ -f "${root_dir}/assets/eon-apps-button.png" ]; then
        (
            cd "$root_dir"
            {
                find applets -path '*/target' -prune -o -type f -print
                printf '%s\n' assets/eon-apps-button.png
            } | LC_ALL=C sort | xargs sha256sum | sha256sum | awk '{print $1}'
        )
    fi
}

compute_comp_hash() {
    root_dir="$1"
    if [ -f "${root_dir}/patches/cosmic-comp-smooth-animations.patch" ]; then
        sha256sum "${root_dir}/patches/cosmic-comp-smooth-animations.patch" | awk '{print $1}'
    fi
}

compute_config_hash() {
    root_dir="$1"
    if [ -d "${root_dir}/config/cosmic" ]; then
        (
            cd "$root_dir"
            find config/cosmic -type f | LC_ALL=C sort | xargs sha256sum | sha256sum | awk '{print $1}'
        )
    fi
}

notify_desktop() {
    title="$1"
    body="$2"
    command -v notify-send >/dev/null 2>&1 || return 0
    for bus in /run/user/*/bus; do
        [ -S "$bus" ] || continue
        uid="$(basename "$(dirname "$bus")")"
        user_name="$(awk -F: -v u="$uid" '$3 == u { print $1; exit }' /etc/passwd 2>/dev/null || true)"
        [ -n "$user_name" ] || continue
        env EON_N_TITLE="$title" EON_N_BODY="$body" \
            su -s /bin/sh "$user_name" -c \
            "DBUS_SESSION_BUS_ADDRESS='unix:path=${bus}' notify-send -a 'Eon OS' -i update-manager -- \"\$EON_N_TITLE\" \"\$EON_N_BODY\"" \
            >/dev/null 2>&1 || true
    done
}

install_prebuilt_ota_applets() {
    expected_hash="$1"
    ota_dir="${WORK_DIR}/ota-bundle"
    mkdir -p "$ota_dir"
    base_dl="https://github.com/${REPO_SLUG}/releases/download/ota-latest"

    log "Checking prebuilt musl applet bundle (ota-latest)..."
    curl -fsSL --connect-timeout 8 --max-time 120 \
        "${base_dl}/eon-applets-x86_64-musl.tar.gz" -o "${ota_dir}/bundle.tar.gz" || return 1
    curl -fsSL --connect-timeout 8 --max-time 30 \
        "${base_dl}/eon-applets-x86_64-musl.tar.gz.sha256" -o "${ota_dir}/bundle.sha256" || return 1

    expected_tar_sha="$(awk 'NR==1{print $1}' "${ota_dir}/bundle.sha256")"
    actual_tar_sha="$(sha256sum "${ota_dir}/bundle.tar.gz" | awk '{print $1}')"
    if [ -z "$expected_tar_sha" ] || [ "$expected_tar_sha" != "$actual_tar_sha" ]; then
        log "OTA tarball SHA-256 verification failed."
        return 1
    fi

    mkdir -p "${ota_dir}/unpack"
    tar -xzf "${ota_dir}/bundle.tar.gz" -C "${ota_dir}/unpack" || return 1
    if [ ! -f "${ota_dir}/unpack/eon-applet-hub" ]; then
        return 1
    fi
    if ! check_not_glibc_binary "${ota_dir}/unpack/eon-applet-hub"; then
        log "Rejected non-musl OTA applet binary."
        return 1
    fi

    if [ -n "$expected_hash" ] && [ -f "${ota_dir}/unpack/applets-src.sha256" ]; then
        bundle_hash="$(tr -d '[:space:]' < "${ota_dir}/unpack/applets-src.sha256")"
        if [ "$bundle_hash" != "$expected_hash" ]; then
            log "Prebuilt ota-latest bundle is still from an older applet source (${bundle_hash}; want ${expected_hash})."
            return 2
        fi
    fi

    if [ -x /usr/bin/eon-update-applets ]; then
        /usr/bin/eon-update-applets --from-dir "${ota_dir}/unpack" --no-restart
    else
        install -m 0755 "${ota_dir}/unpack/eon-applet-hub" /usr/bin/eon-applet-hub
        [ -f "${ota_dir}/unpack/eon-applet-drawer" ] && install -m 0755 "${ota_dir}/unpack/eon-applet-drawer" /usr/bin/eon-applet-drawer
        [ -f "${ota_dir}/unpack/org.eonos.AppletHub.desktop" ] && install -m 0644 "${ota_dir}/unpack/org.eonos.AppletHub.desktop" /usr/share/applications/org.eonos.AppletHub.desktop
        [ -f "${ota_dir}/unpack/org.eonos.AppletDrawer.desktop" ] && install -m 0644 "${ota_dir}/unpack/org.eonos.AppletDrawer.desktop" /usr/share/applications/org.eonos.AppletDrawer.desktop
    fi
    return 0
}

install_prebuilt_ota_comp() {
    expected_hash="$1"
    comp_dir="${WORK_DIR}/ota-comp"
    mkdir -p "$comp_dir"
    base_dl="https://github.com/${REPO_SLUG}/releases/download/ota-latest"

    log "Checking prebuilt musl cosmic-comp bundle (ota-latest)..."
    curl -fsSL --connect-timeout 8 --max-time 180 \
        "${base_dl}/eon-cosmic-comp-x86_64-musl.tar.gz" -o "${comp_dir}/comp.tar.gz" || return 1
    curl -fsSL --connect-timeout 8 --max-time 30 \
        "${base_dl}/eon-cosmic-comp-x86_64-musl.tar.gz.sha256" -o "${comp_dir}/comp.sha256" || return 1

    expected_tar_sha="$(awk 'NR==1{print $1}' "${comp_dir}/comp.sha256")"
    actual_tar_sha="$(sha256sum "${comp_dir}/comp.tar.gz" | awk '{print $1}')"
    if [ -z "$expected_tar_sha" ] || [ "$expected_tar_sha" != "$actual_tar_sha" ]; then
        log "OTA cosmic-comp tarball SHA-256 verification failed."
        return 1
    fi

    mkdir -p "${comp_dir}/unpack"
    tar -xzf "${comp_dir}/comp.tar.gz" -C "${comp_dir}/unpack" || return 1
    if [ ! -f "${comp_dir}/unpack/cosmic-comp" ]; then
        return 1
    fi
    if ! check_not_glibc_binary "${comp_dir}/unpack/cosmic-comp"; then
        log "Rejected non-musl OTA cosmic-comp binary."
        return 1
    fi

    if [ -n "$expected_hash" ] && [ -f "${comp_dir}/unpack/comp-patch.sha256" ]; then
        bundle_hash="$(tr -d '[:space:]' < "${comp_dir}/unpack/comp-patch.sha256")"
        if [ "$bundle_hash" != "$expected_hash" ]; then
            log "Prebuilt cosmic-comp bundle is from an older patch (${bundle_hash}; want ${expected_hash})."
            return 2
        fi
    fi

    mkdir -p /usr/local/bin
    install -m 0755 "${comp_dir}/unpack/cosmic-comp" /usr/local/bin/cosmic-comp.new
    mv -f /usr/local/bin/cosmic-comp.new /usr/local/bin/cosmic-comp
    return 0
}

build_patched_comp_local() {
    patch_file="$1"
    [ -f "$patch_file" ] || return 1
    log "Compiling patched cosmic-comp (epoch-1.12.0) locally..."
    apk add --no-cache --virtual .eon-comp-ota-build \
        cargo rust pkgconf git patch musl-dev \
        libdisplay-info-dev mesa-dev libdrm-dev libinput-dev pixman-dev \
        libseat-dev eudev-dev libxkbcommon-dev wayland-dev dbus-dev expat-dev || return 1

    comp_build="${WORK_DIR}/comp-build"
    mkdir -p "$comp_build"
    rc=0
    (
        set -eu
        git clone --depth 1 --branch epoch-1.12.0 https://github.com/pop-os/cosmic-comp.git "${comp_build}/src"
        cd "${comp_build}/src"
        patch -p1 -i "$patch_file"
        CARGO_HOME="${comp_build}/cargo" \
        CARGO_NET_GIT_FETCH_WITH_CLI=true \
        CARGO_PROFILE_RELEASE_LTO=thin \
            cargo build --release --no-default-features --features logind
        mkdir -p /usr/local/bin
        install -m 0755 "${comp_build}/src/target/release/cosmic-comp" /usr/local/bin/cosmic-comp.new
        mv -f /usr/local/bin/cosmic-comp.new /usr/local/bin/cosmic-comp
    ) || rc=$?
    apk del .eon-comp-ota-build >/dev/null 2>&1 || true
    return "$rc"
}

sync_managed_cosmic_files() {
    src_cfg="$1"
    [ -d "$src_cfg" ] || return 0

    mkdir -p /usr/share/cosmic /etc/skel/.config/cosmic
    cp -af "${src_cfg}/." /usr/share/cosmic/
    cp -af "${src_cfg}/." /etc/skel/.config/cosmic/
    if [ -d /var/lib/cosmic-greeter/.config/cosmic ]; then
        cp -af "${src_cfg}/." /var/lib/cosmic-greeter/.config/cosmic/
        chown -R cosmic-greeter:cosmic-greeter /var/lib/cosmic-greeter/.config/cosmic 2>/dev/null || true
    fi

    # Propagate safe Eon system defaults (panel, cursor, window buttons, shortcuts)
    # to active user profiles without overwriting custom layouts or favorites.
    managed_keys="
        com.system76.CosmicPanel.Panel/v1/size
        com.system76.CosmicComp/v1/cursor_size
        com.system76.CosmicComp/v1/active_hint
        com.system76.CosmicTk/v1/icon_theme
        com.system76.CosmicTk/v1/show_maximize
        com.system76.CosmicTk/v1/show_minimize
        com.system76.CosmicTheme.Dark/v2/cursor_theme
        com.system76.CosmicTheme.Dark.Builder/v2/cursor_theme
        com.system76.CosmicTheme.Light/v2/cursor_theme
        com.system76.CosmicTheme.Light.Builder/v2/cursor_theme
        com.system76.CosmicSettings.Shortcuts/v1/custom
        com.system76.CosmicSettings.Shortcuts/v1/system_actions
    "
    for home_dir in /home/*; do
        [ -d "${home_dir}/.config/cosmic" ] || continue
        u="$(basename "$home_dir")"
        for rel in $managed_keys; do
            if [ -f "${src_cfg}/${rel}" ]; then
                mkdir -p "$(dirname "${home_dir}/.config/cosmic/${rel}")"
                install -m 0644 "${src_cfg}/${rel}" "${home_dir}/.config/cosmic/${rel}"
            fi
        done
        if [ -f "${src_cfg}/com.system76.CosmicComp/v1/input_touchpad" ] && [ ! -f "${home_dir}/.config/cosmic/com.system76.CosmicComp/v1/input_touchpad" ]; then
            mkdir -p "${home_dir}/.config/cosmic/com.system76.CosmicComp/v1"
            install -m 0644 "${src_cfg}/com.system76.CosmicComp/v1/input_touchpad" "${home_dir}/.config/cosmic/com.system76.CosmicComp/v1/input_touchpad"
        fi
        if [ -f "${src_cfg}/com.system76.CosmicComp/v1/xkb_config" ] && [ ! -f "${home_dir}/.config/cosmic/com.system76.CosmicComp/v1/xkb_config" ]; then
            mkdir -p "${home_dir}/.config/cosmic/com.system76.CosmicComp/v1"
            install -m 0644 "${src_cfg}/com.system76.CosmicComp/v1/xkb_config" "${home_dir}/.config/cosmic/com.system76.CosmicComp/v1/xkb_config"
        fi
        chown -R "${u}:${u}" "${home_dir}/.config/cosmic" 2>/dev/null || true
    done
}

sync_system_files_from_repo() {
    src="$1"

    cp -f "${src}/scripts/update-applets.sh" /usr/bin/eon-update-applets.new && chmod 0755 /usr/bin/eon-update-applets.new && mv -f /usr/bin/eon-update-applets.new /usr/bin/eon-update-applets
    if [ -f "${src}/scripts/eon-update.sh" ]; then
        cp -f "${src}/scripts/eon-update.sh" /usr/bin/eon-update.new
        chmod 0755 /usr/bin/eon-update.new
        mv -f /usr/bin/eon-update.new /usr/bin/eon-update
    fi
    if [ -f "${src}/scripts/eon-secureboot" ]; then
        cp -f "${src}/scripts/eon-secureboot" /usr/bin/eon-secureboot.new
        chmod 0755 /usr/bin/eon-secureboot.new
        mv -f /usr/bin/eon-secureboot.new /usr/bin/eon-secureboot
    fi
    if [ -f "${src}/scripts/90-eon-secureboot.hook" ]; then
        mkdir -p /etc/kernel-hooks.d
        install -m 0755 "${src}/scripts/90-eon-secureboot.hook" /etc/kernel-hooks.d/90-eon-secureboot.hook
    fi
    [ -f "${src}/scripts/org.eonos.Update.desktop" ] && install -m 0644 "${src}/scripts/org.eonos.Update.desktop" /usr/share/applications/org.eonos.Update.desktop

    for d in "${src}/applets/desktop"/*.desktop; do
        [ -f "$d" ] || continue
        install -m 0644 "$d" "/usr/share/applications/$(basename "$d")"
    done
    if [ -f /usr/share/applications/org.eonos.AppletHub.desktop ] && ! grep -q '^X-HostWaylandDisplay=' /usr/share/applications/org.eonos.AppletHub.desktop; then
        awk '{print} /^X-CosmicHoverPopup=/{print "X-HostWaylandDisplay=true"; added=1} END{if(!added) print "X-HostWaylandDisplay=true"}' \
            /usr/share/applications/org.eonos.AppletHub.desktop > "${WORK_DIR}/org.eonos.AppletHub.desktop"
        install -m 0644 "${WORK_DIR}/org.eonos.AppletHub.desktop" /usr/share/applications/org.eonos.AppletHub.desktop
    fi

    if [ -f "${src}/assets/eon-apps-button.png" ]; then
        mkdir -p /usr/share/icons/hicolor/128x128/apps
        install -m 0644 "${src}/assets/eon-apps-button.png" /usr/share/icons/hicolor/128x128/apps/org.eonos.AppletDrawer.png
    fi

    if [ -d "${src}/greeter" ]; then
        mkdir -p /usr/libexec /usr/share/eon-greeter
        [ -f "${src}/greeter/eon-greeter" ] && install -m 0755 "${src}/greeter/eon-greeter" /usr/libexec/eon-greeter
        [ -f "${src}/greeter/style.css" ] && install -m 0644 "${src}/greeter/style.css" /usr/share/eon-greeter/style.css
        cat > /usr/libexec/eon-cosmic-greeter-start <<'EOF_GREETER_START'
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
EOF_GREETER_START
        chmod 0755 /usr/libexec/eon-cosmic-greeter-start

        mkdir -p /usr/libexec/eon-shims /usr/local/bin
        cat > /usr/libexec/eon-shims/cosmic-greeter <<'EOF_LOCK_SHIM'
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
EOF_LOCK_SHIM
        chmod 0755 /usr/libexec/eon-shims/cosmic-greeter
        ln -sfn /usr/libexec/eon-shims/cosmic-greeter /usr/local/bin/cosmic-greeter

        cat > /usr/libexec/eon-lock-screen <<'EOF_LOCK_TRIGGER'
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
EOF_LOCK_TRIGGER
        chmod 0755 /usr/libexec/eon-lock-screen

        if [ -f /usr/libexec/eon-start-cosmic ] && ! grep -q '/usr/libexec/eon-shims' /usr/libexec/eon-start-cosmic; then
            awk '
                /exec \/usr\/bin\/start-cosmic/ {
                    print "if [ -d /usr/libexec/eon-shims ]; then"
                    print "    export PATH=\"/usr/libexec/eon-shims:${PATH}\""
                    print "fi"
                }
                { print }
            ' /usr/libexec/eon-start-cosmic > "${WORK_DIR}/eon-start-cosmic-shim"
            install -m 0755 "${WORK_DIR}/eon-start-cosmic-shim" /usr/libexec/eon-start-cosmic
        fi
    fi

    if [ -f "${src}/scripts/eon-default-scale" ]; then
        mkdir -p /usr/libexec
        install -m 0755 "${src}/scripts/eon-default-scale" /usr/libexec/eon-default-scale
        if [ -f /usr/libexec/eon-start-cosmic ] && ! grep -q '/usr/libexec/eon-default-scale' /usr/libexec/eon-start-cosmic; then
            awk '
                /exec \/usr\/bin\/start-cosmic/ {
                    print "if [ -x /usr/libexec/eon-default-scale ]; then"
                    print "    (/usr/libexec/eon-default-scale >/dev/null 2>&1 &)"
                    print "fi"
                }
                { print }
            ' /usr/libexec/eon-start-cosmic > "${WORK_DIR}/eon-start-cosmic-scale"
            install -m 0755 "${WORK_DIR}/eon-start-cosmic-scale" /usr/libexec/eon-start-cosmic
        fi
    fi

    if [ -d "${src}/wallpapers" ]; then
        mkdir -p /usr/share/backgrounds/eon
        cp -af "${src}/wallpapers/." /usr/share/backgrounds/eon/
    fi
    # Remove legacy /usr/share/backgrounds/cosmic symlink so Settings doesn't list every wallpaper twice.
    if [ -L /usr/share/backgrounds/cosmic ]; then
        rm -f /usr/share/backgrounds/cosmic
    fi

    if [ -f "${src}/config/cosmic/com.system76.CosmicComp/v1/cursor_size" ] && [ ! -d /usr/share/icons/breeze_cursors/cursors ]; then
        apk add --no-cache breeze-cursors >/dev/null 2>&1 || true
    fi
    if [ -d /usr/share/icons/breeze_cursors/cursors ]; then
        mkdir -p /usr/share/icons/default
        printf '[Icon Theme]\nInherits=breeze_cursors\n' > /usr/share/icons/default/index.theme
        chmod 0644 /usr/share/icons/default/index.theme
        for gtk_ver in gtk-3.0 gtk-4.0; do
            ini="/etc/xdg/${gtk_ver}/settings.ini"
            if [ -f "$ini" ]; then
                awk '!/^gtk-cursor-theme-name=/ && !/^gtk-cursor-theme-size=/ { print }' "$ini" > "${WORK_DIR}/gtk_ini"
                printf 'gtk-cursor-theme-name=breeze_cursors\ngtk-cursor-theme-size=20\n' >> "${WORK_DIR}/gtk_ini"
                install -m 0644 "${WORK_DIR}/gtk_ini" "$ini"
            fi
        done
        if [ -f /usr/libexec/eon-start-cosmic ] && ! grep -q 'XCURSOR_THEME=' /usr/libexec/eon-start-cosmic; then
            awk '
                /exec \/usr\/bin\/start-cosmic/ {
                    print "export XCURSOR_THEME=\"${XCURSOR_THEME:-breeze_cursors}\""
                    print "export XCURSOR_SIZE=\"${XCURSOR_SIZE:-20}\""
                }
                { print }
            ' /usr/libexec/eon-start-cosmic > "${WORK_DIR}/eon-start-cosmic"
            install -m 0755 "${WORK_DIR}/eon-start-cosmic" /usr/libexec/eon-start-cosmic
        fi
    fi

    sync_managed_cosmic_files "${src}/config/cosmic"

    # Sync hardware support packages, udev backlight/hwdb rules, and OpenRC coldplug/NM ordering.
    missing_hw=""
    for hw_pkg in accountsservice brightnessctl brightnessctl-udev cage chrony chrony-openrc gtk4-layer-shell eudev-hwids hwdata iw libinput libinput-udev libnotify linux-firmware-amdgpu linux-firmware-i915 linux-firmware-radeon linux-firmware-xe networkmanager-cli networkmanager-tui pciutils pipewire-tools pulseaudio-utils tzdata usbutils bluez-firmware bluez-hid2hci bluez-obexd bluez-btmgmt bluez-cups sbc libldac libfreeaptx liblc3 fdk-aac spandsp cups cups-openrc cups-client cups-filters cups-pk-helper cups-pdf avahi avahi-openrc avahi-tools brlaser splix hplip hplip-ppd gutenprint-cups ghostscript qpdf; do
        apk info -e "$hw_pkg" >/dev/null 2>&1 || missing_hw="${missing_hw} ${hw_pkg}"
    done
    if [ -n "$missing_hw" ]; then
        log "Installing missing hardware/network/backlight packages:${missing_hw}"
        # shellcheck disable=SC2086
        apk add --no-cache $missing_hw >/dev/null 2>&1 || true
    fi

    # Ensure standard desktop/editor/office/emoji font pack is installed and cached.
    missing_fonts=""
    for font_pkg in fontconfig font-inter font-dejavu font-noto font-noto-emoji font-noto-georgian font-noto-armenian font-liberation font-liberation-sans-narrow font-carlito font-freefont font-roboto font-opensans font-fira-mono-ttf font-jetbrains-mono font-nerd-fonts-symbols; do
        apk info -e "$font_pkg" >/dev/null 2>&1 || missing_fonts="${missing_fonts} ${font_pkg}"
    done
    if [ -n "$missing_fonts" ]; then
        log "Installing missing system fonts:${missing_fonts}"
        # shellcheck disable=SC2086
        apk add --no-cache $missing_fonts >/dev/null 2>&1 || true
        command -v fc-cache >/dev/null 2>&1 && fc-cache -f >/dev/null 2>&1 || true
    fi

    mkdir -p /etc/udev/rules.d /etc/NetworkManager/conf.d /etc/conf.d /etc/init.d /etc/polkit-1/rules.d
    cat > /etc/polkit-1/rules.d/51-network-power.rules <<'EOF_POLKIT'
/* Allow Eon OS desktop users and greeter session to manage network, Bluetooth, storage, and power actions seamlessly. */
polkit.addRule(function(action, subject) {
    if ((subject.isInGroup("users") || subject.isInGroup("wheel") || subject.isInGroup("netdev") || subject.isInGroup("plugdev")) && (
        action.id.indexOf("org.freedesktop.NetworkManager.") === 0 ||
        action.id.indexOf("org.freedesktop.login1.") === 0 ||
        action.id.indexOf("org.freedesktop.upower.") === 0 ||
        action.id.indexOf("org.freedesktop.UPower.") === 0 ||
        action.id.indexOf("net.hadess.PowerProfiles.") === 0 ||
        action.id.indexOf("org.bluez.") === 0 ||
        action.id.indexOf("org.opensuse.cupspkhelper.") === 0 ||
        action.id.indexOf("org.freedesktop.rfkill.") === 0 ||
        action.id.indexOf("org.freedesktop.udisks2.") === 0 ||
        action.id.indexOf("org.freedesktop.timedate1.") === 0
    )) {
        return polkit.Result.YES;
    }
    if (subject.user === "cosmic-greeter" && (
        action.id.indexOf("org.freedesktop.login1.power-off") === 0 ||
        action.id.indexOf("org.freedesktop.login1.reboot") === 0 ||
        action.id.indexOf("org.freedesktop.login1.suspend") === 0
    )) {
        return polkit.Result.YES;
    }
});
EOF_POLKIT
    chmod 0644 /etc/polkit-1/rules.d/51-network-power.rules
    cat > /etc/udev/rules.d/85-eon-backlight.rules <<'EOF_BL'
# Allow desktop session users in the 'video' group to adjust screen backlight via sysfs.
ACTION=="add|change", SUBSYSTEM=="backlight", RUN+="/bin/chgrp video /sys/class/backlight/%k/brightness", RUN+="/bin/chmod 0664 /sys/class/backlight/%k/brightness"
EOF_BL
    chmod 0644 /etc/udev/rules.d/85-eon-backlight.rules

    mkdir -p /etc/modprobe.d
    cat > /etc/modprobe.d/eon-drm.conf <<'EOF_DRM_MOD'
# Keep DRM connector hotplug polling enabled for universal Intel/AMD external displays.
options drm_kms_helper poll=1
EOF_DRM_MOD
    chmod 0644 /etc/modprobe.d/eon-drm.conf

    cat > /etc/udev/rules.d/86-eon-drm-hotplug.rules <<'EOF_DRM_UDEV'
# Ensure desktop session users can access DRM cards/render nodes and hotplug external displays.
SUBSYSTEM=="drm", KERNEL=="card[0-9]*", GROUP="video", MODE="0660", TAG+="uaccess"
SUBSYSTEM=="drm", KERNEL=="renderD[0-9]*", GROUP="render", MODE="0666", TAG+="uaccess"
EOF_DRM_UDEV
    chmod 0644 /etc/udev/rules.d/86-eon-drm-hotplug.rules

    touch /etc/modules
    for mod in i2c-dev i2c-hid i2c-hid-acpi hid-multitouch elan_i2c synaptics_i2c psmouse uhid hidp btusb bnep rfcomm; do
        grep -qx "$mod" /etc/modules 2>/dev/null || printf '%s\n' "$mod" >> /etc/modules
    done
    command -v modprobe >/dev/null 2>&1 && {
        modprobe uhid >/dev/null 2>&1 || true
        modprobe hidp >/dev/null 2>&1 || true
    }

    # Ensure printing groups, CUPS config, USB printer udev rule, and services are enabled.
    for grp in lp lpadmin; do
        getent group "$grp" >/dev/null 2>&1 || addgroup "$grp" >/dev/null 2>&1 || true
    done
    for udir in /home/*; do
        [ -d "$udir" ] || continue
        u="$(basename "$udir")"
        id -u "$u" >/dev/null 2>&1 || continue
        addgroup "$u" lp >/dev/null 2>&1 || usermod -a -G lp "$u" >/dev/null 2>&1 || true
        addgroup "$u" lpadmin >/dev/null 2>&1 || usermod -a -G lpadmin "$u" >/dev/null 2>&1 || true
    done
    if [ -f /etc/cups/cups-files.conf ]; then
        if grep -qE '^[#[:space:]]*SystemGroup[[:space:]]' /etc/cups/cups-files.conf; then
            sed -i -E 's/^[#[:space:]]*SystemGroup[[:space:]].*/SystemGroup lpadmin wheel root/' /etc/cups/cups-files.conf
        else
            printf '\nSystemGroup lpadmin wheel root\n' >> /etc/cups/cups-files.conf
        fi
    fi
    cat > /etc/udev/rules.d/87-eon-printers.rules <<'EOF_PRN_UDEV'
# Allow desktop users and CUPS to access USB printers seamlessly.
SUBSYSTEM=="usb", ATTR{bInterfaceClass}=="07", GROUP="lp", MODE="0660", TAG+="uaccess"
EOF_PRN_UDEV
    chmod 0644 /etc/udev/rules.d/87-eon-printers.rules
    if command -v rc-update >/dev/null 2>&1; then
        [ -x /etc/init.d/bluetooth ] && rc-update add bluetooth default >/dev/null 2>&1 || true
        [ -x /etc/init.d/avahi-daemon ] && rc-update add avahi-daemon default >/dev/null 2>&1 || true
        [ -x /etc/init.d/cupsd ] && rc-update add cupsd default >/dev/null 2>&1 || true
    fi
    if command -v rc-service >/dev/null 2>&1; then
        if [ -x /etc/init.d/avahi-daemon ]; then
            rc-service avahi-daemon status >/dev/null 2>&1 || rc-service avahi-daemon start >/dev/null 2>&1 || true
        fi
        if [ -x /etc/init.d/cupsd ]; then
            rc-service cupsd status >/dev/null 2>&1 || rc-service cupsd start >/dev/null 2>&1 || true
        fi
    fi

    cat > /etc/NetworkManager/conf.d/10-eon-network.conf <<'EOF_NM_CONF'
[main]
plugins=keyfile

[ifupdown]
managed=true

[device]
wifi.scan-rand-mac-address=no

[connection]
wifi.powersave=2
EOF_NM_CONF
    chmod 0644 /etc/NetworkManager/conf.d/10-eon-network.conf

    cat > /etc/conf.d/networkmanager <<'EOF_NM_CONFD'
rc_need="dbus"
rc_after="udev-settle hwdrivers modules eon-hw-ready"
EOF_NM_CONFD
    chmod 0644 /etc/conf.d/networkmanager

    cat > /etc/init.d/eon-hw-ready <<'EOF_HW_INIT'
#!/sbin/openrc-run

description="Coldplug input, backlight, and Wi-Fi hardware and normalize runtime permissions"

depend() {
    need sysfs udev
    after modules hwdrivers udev-settle udev-postmount
    before networkmanager cosmic-greeter-daemon cosmic-greeter
}

start() {
    ebegin "Finalizing hardware initialization (input, backlight, Wi-Fi)"
    find /sys/devices -name modalias -type f -print0 2>/dev/null \
        | xargs -0 sort -u \
        | xargs modprobe -b -a 2>/dev/null || true

    if command -v udevadm >/dev/null 2>&1; then
        udevadm trigger --type=subsystems --action=add >/dev/null 2>&1 || true
        udevadm trigger --type=devices --action=change --subsystem-match=input --subsystem-match=backlight --subsystem-match=drm >/dev/null 2>&1 || true
        udevadm trigger --type=devices --action=add --subsystem-match=net >/dev/null 2>&1 || true
        udevadm settle --timeout=5 >/dev/null 2>&1 || true
    fi

    for bl in /sys/class/backlight/*/brightness; do
        [ -e "$bl" ] || continue
        chgrp video "$bl" 2>/dev/null || true
        chmod 0664 "$bl" 2>/dev/null || true
    done

    if command -v rfkill >/dev/null 2>&1; then
        rfkill unblock wifi >/dev/null 2>&1 || true
    fi
    eend 0
}
EOF_HW_INIT
    chmod 0755 /etc/init.d/eon-hw-ready

    if command -v rc-update >/dev/null 2>&1; then
        rc-update add sysfs sysinit >/dev/null 2>&1 || true
        rc-update add eon-hw-ready boot >/dev/null 2>&1 || true
    fi

    if [ -x /usr/libexec/accounts-daemon ]; then
        cat > /etc/init.d/accounts-daemon <<'EOF_ACCOUNTS'
#!/sbin/openrc-run

supervisor=supervise-daemon
name="AccountsService Daemon"
description="D-Bus interface for user accounts and profile avatars (org.freedesktop.Accounts)"
command="/usr/libexec/accounts-daemon"
rc_timeout_stopsec="5"

depend() {
    need dbus localmount
    after elogind polkit
    before cosmic-greeter-daemon cosmic-greeter
}

start_pre() {
    checkpath -d -m 0775 /var/lib/AccountsService
    checkpath -d -m 0775 /var/lib/AccountsService/icons
    checkpath -d -m 0700 /var/lib/AccountsService/users
}
EOF_ACCOUNTS
        chmod 0755 /etc/init.d/accounts-daemon
        mkdir -p /var/lib/AccountsService/icons /var/lib/AccountsService/users
        chmod 0775 /var/lib/AccountsService /var/lib/AccountsService/icons
        chmod 0700 /var/lib/AccountsService/users
        if command -v rc-update >/dev/null 2>&1; then
            rc-update add accounts-daemon default >/dev/null 2>&1 || true
        fi
        if command -v rc-service >/dev/null 2>&1 && rc-service dbus status >/dev/null 2>&1; then
            rc-service accounts-daemon status >/dev/null 2>&1 || rc-service accounts-daemon start >/dev/null 2>&1 || true
        fi
    fi

    # Sync Eon OS org.freedesktop.timedate1 service (timezone + NTP support for COSMIC Settings).
    if [ -f "${src}/services/eon-timedated/eon-timedated" ]; then
        mkdir -p \
            /usr/libexec \
            /usr/share/dbus-1/system.d \
            /usr/share/dbus-1/system-services \
            /usr/share/polkit-1/actions \
            /etc/init.d
        install -m 0755 "${src}/services/eon-timedated/eon-timedated" /usr/libexec/eon-timedated
        install -m 0644 "${src}/services/eon-timedated/org.freedesktop.timedate1.conf" /usr/share/dbus-1/system.d/org.freedesktop.timedate1.conf
        install -m 0644 "${src}/services/eon-timedated/org.freedesktop.timedate1.service" /usr/share/dbus-1/system-services/org.freedesktop.timedate1.service
        install -m 0644 "${src}/services/eon-timedated/org.freedesktop.timedate1.policy" /usr/share/polkit-1/actions/org.freedesktop.timedate1.policy
        install -m 0755 "${src}/services/eon-timedated/eon-timedated.initd" /etc/init.d/eon-timedated
        if [ ! -e /etc/localtime ] && [ -f /usr/share/zoneinfo/Europe/Kyiv ]; then
            ln -sf /usr/share/zoneinfo/Europe/Kyiv /etc/localtime
            printf 'Europe/Kyiv\n' > /etc/timezone
            chmod 0644 /etc/timezone
        fi
        if command -v rc-update >/dev/null 2>&1; then
            rc-update add eon-timedated default >/dev/null 2>&1 || true
            [ -x /etc/init.d/chronyd ] && rc-update add chronyd default >/dev/null 2>&1 || true
        fi
        if command -v rc-service >/dev/null 2>&1 && rc-service dbus status >/dev/null 2>&1; then
            if command -v dbus-send >/dev/null 2>&1; then
                dbus-send --system --type=method_call --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.ReloadConfig >/dev/null 2>&1 || true
            fi
            rc-service eon-timedated restart >/dev/null 2>&1 || rc-service eon-timedated start >/dev/null 2>&1 || true
            if [ -x /etc/init.d/chronyd ]; then
                rc-service chronyd status >/dev/null 2>&1 || rc-service chronyd start >/dev/null 2>&1 || true
            fi
        fi
    fi

    if [ -f "${src}/services/eon-notify-bridge/eon-notify-bridge" ]; then
        mkdir -p /usr/libexec
        install -m 0755 "${src}/services/eon-notify-bridge/eon-notify-bridge" /usr/libexec/eon-notify-bridge
    fi

    if command -v udevadm >/dev/null 2>&1; then
        if [ ! -s /etc/udev/hwdb.bin ] && [ ! -s /usr/lib/udev/hwdb.bin ]; then
            udevadm hwdb --update >/dev/null 2>&1 || true
        fi
        udevadm control --reload-rules >/dev/null 2>&1 || true
        udevadm trigger --type=devices --action=change --subsystem-match=backlight >/dev/null 2>&1 || true
    fi
    for bl in /sys/class/backlight/*/brightness; do
        [ -e "$bl" ] || continue
        chgrp video "$bl" 2>/dev/null || true
        chmod 0664 "$bl" 2>/dev/null || true
    done
    command -v rfkill >/dev/null 2>&1 && rfkill unblock wifi >/dev/null 2>&1 || true

    # Migrate legacy hourly / network-dispatcher OTA triggers to monthly notification-only checks.
    if is_installed_system; then
        cat > /etc/os-release <<'EOF_OSREL'
NAME="EON OS"
PRETTY_NAME="EON OS 3.0 (Cyan)"
ID=eon
ID_LIKE=alpine
VERSION="3.0 (Cyan)"
VERSION_ID=3.0
VERSION_CODENAME=cyan
VARIANT="Eon COSMIC"
VARIANT_ID=cosmic
HOME_URL="https://github.com/Alkansius/EONos"
LOGO=eon-os-logo
EOF_OSREL
        chmod 0644 /etc/os-release
        cat > /etc/issue <<'EOF_ISSUE'
EON OS 3.0 "Cyan" (\l)

EOF_ISSUE
        chmod 0644 /etc/issue
        rm -f /etc/periodic/hourly/eon-ota-sync /etc/NetworkManager/dispatcher.d/90-eon-ota
        mkdir -p /etc/periodic/monthly
        cat > /etc/periodic/monthly/eon-ota-check <<'EOF_CRON'
#!/bin/sh
[ -x /usr/bin/eon-update ] || exit 0
exec /usr/bin/eon-update --notify-if-available
EOF_CRON
        chmod 0755 /etc/periodic/monthly/eon-ota-check

        if [ -x /etc/init.d/crond ] && command -v rc-update >/dev/null 2>&1; then
            rc-update add crond default >/dev/null 2>&1 || true
            rc-service crond status >/dev/null 2>&1 || rc-service crond start >/dev/null 2>&1 || true
        fi
    fi

    gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || true
}

# ---------------------------------------------------------------------------
# EON OS Edge (EON Shell / EON Frame) OTA Helpers
# ---------------------------------------------------------------------------
atomic_install_bin() {
    src_bin="$1"
    dst_bin="$2"
    [ -f "$src_bin" ] || return 1
    if ! check_not_glibc_binary "$src_bin"; then
        log "Rejected non-musl binary: $(basename "$src_bin")"
        return 1
    fi
    mkdir -p "$(dirname "$dst_bin")"
    cp -f "$src_bin" "${dst_bin}.new"
    chmod 0755 "${dst_bin}.new"
    mv -f "${dst_bin}.new" "$dst_bin"
}

compute_shell_src_hash() {
    root_dir="$1"
    if [ -d "${root_dir}/crates" ]; then
        (
            cd "$root_dir"
            {
                find crates -path '*/target' -prune -o -type f -print
                [ -f Cargo.toml ] && printf '%s\n' Cargo.toml
                [ -f Cargo.lock ] && printf '%s\n' Cargo.lock
                [ -f patches/eon-frame-labwc.patch ] && printf '%s\n' patches/eon-frame-labwc.patch
            } | LC_ALL=C sort | xargs sha256sum | sha256sum | awk '{print $1}'
        )
    fi
}

sync_eon_shell_base_from_os_repo() {
    src="$1"
    if [ -f "${src}/scripts/eon-update.sh" ]; then
        cp -f "${src}/scripts/eon-update.sh" /usr/bin/eon-update.new
        chmod 0755 /usr/bin/eon-update.new
        mv -f /usr/bin/eon-update.new /usr/bin/eon-update
    fi
    if [ -f "${src}/scripts/eon-secureboot" ]; then
        cp -f "${src}/scripts/eon-secureboot" /usr/bin/eon-secureboot.new
        chmod 0755 /usr/bin/eon-secureboot.new
        mv -f /usr/bin/eon-secureboot.new /usr/bin/eon-secureboot
    fi
    if [ -f "${src}/scripts/90-eon-secureboot.hook" ]; then
        mkdir -p /etc/kernel-hooks.d
        install -m 0755 "${src}/scripts/90-eon-secureboot.hook" /etc/kernel-hooks.d/90-eon-secureboot.hook
    fi
    if [ -d "${src}/wallpapers" ]; then
        mkdir -p /usr/share/backgrounds/eon
        cp -af "${src}/wallpapers/." /usr/share/backgrounds/eon/
    fi
    if [ -f "${src}/services/eon-timedated/eon-timedated" ]; then
        mkdir -p /usr/libexec /usr/share/dbus-1/system.d /usr/share/dbus-1/system-services /usr/share/polkit-1/actions /etc/init.d
        install -m 0755 "${src}/services/eon-timedated/eon-timedated" /usr/libexec/eon-timedated
        install -m 0644 "${src}/services/eon-timedated/org.freedesktop.timedate1.conf" /usr/share/dbus-1/system.d/org.freedesktop.timedate1.conf
        install -m 0644 "${src}/services/eon-timedated/org.freedesktop.timedate1.service" /usr/share/dbus-1/system-services/org.freedesktop.timedate1.service
        install -m 0644 "${src}/services/eon-timedated/org.freedesktop.timedate1.policy" /usr/share/polkit-1/actions/org.freedesktop.timedate1.policy
        install -m 0755 "${src}/services/eon-timedated/eon-timedated.initd" /etc/init.d/eon-timedated
    fi
    if is_installed_system; then
        cat > /etc/os-release <<'EOF_OSREL'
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
EOF_OSREL
        chmod 0644 /etc/os-release
        cat > /etc/issue <<'EOF_ISSUE'
EON OS 3.0 "Cyan" (\l)

EOF_ISSUE
        chmod 0644 /etc/issue
        rm -f /etc/periodic/hourly/eon-ota-sync /etc/NetworkManager/dispatcher.d/90-eon-ota
        mkdir -p /etc/periodic/monthly
        cat > /etc/periodic/monthly/eon-ota-check <<'EOF_CRON'
#!/bin/sh
[ -x /usr/bin/eon-update ] || exit 0
exec /usr/bin/eon-update --notify-if-available
EOF_CRON
        chmod 0755 /etc/periodic/monthly/eon-ota-check

        if [ -x /etc/init.d/crond ] && command -v rc-update >/dev/null 2>&1; then
            rc-update add crond default >/dev/null 2>&1 || true
            rc-service crond status >/dev/null 2>&1 || rc-service crond start >/dev/null 2>&1 || true
        fi
    fi
}

sync_eon_shell_files_from_repo() {
    src="$1"
    mkdir -p \
        /usr/bin \
        /usr/libexec \
        /usr/share/applications \
        /usr/share/icons/hicolor/scalable/apps \
        /usr/share/themes/EON-Dark/labwc \
        /usr/share/eon-greeter \
        /usr/share/xdg-desktop-portal \
        /etc/wireplumber/wireplumber.conf.d

    [ -d "${src}/share/themes/EON-Dark/labwc" ] && cp -af "${src}/share/themes/EON-Dark/labwc/." /usr/share/themes/EON-Dark/labwc/
    for d in "${src}/share/applications/"*.desktop; do
        [ -f "$d" ] || continue
        install -m 0644 "$d" "/usr/share/applications/$(basename "$d")"
    done
    for ic in "${src}/share/icons/hicolor/scalable/apps/"*.svg; do
        [ -f "$ic" ] || continue
        install -m 0644 "$ic" "/usr/share/icons/hicolor/scalable/apps/$(basename "$ic")"
    done
    if [ -f "${src}/assets/eon-shell-overview.mp4" ]; then
        mkdir -p /usr/share/eon/videos
        install -m 0644 "${src}/assets/eon-shell-overview.mp4" /usr/share/eon/videos/eon-shell-overview.mp4
    fi
    [ -f "${src}/scripts/eon-screenshot" ] && install -m 0755 "${src}/scripts/eon-screenshot" /usr/bin/eon-screenshot
    [ -f "${src}/scripts/eon-idle-apply" ] && install -m 0755 "${src}/scripts/eon-idle-apply" /usr/bin/eon-idle-apply
    [ -f "${src}/scripts/eon-auto-scale" ] && install -m 0755 "${src}/scripts/eon-auto-scale" /usr/bin/eon-auto-scale
    [ -f "${src}/scripts/eon-lock-screen" ] && install -m 0755 "${src}/scripts/eon-lock-screen" /usr/bin/eon-lock-screen
    [ -f "${src}/scripts/eon-start-de" ] && install -m 0755 "${src}/scripts/eon-start-de" /usr/libexec/eon-start-de
    [ -f "${src}/scripts/eon-greeter-start" ] && install -m 0755 "${src}/scripts/eon-greeter-start" /usr/libexec/eon-greeter-start
    [ -f "${src}/greeter/eon-greeter" ] && install -m 0755 "${src}/greeter/eon-greeter" /usr/libexec/eon-greeter
    [ -f "${src}/greeter/style.css" ] && install -m 0644 "${src}/greeter/style.css" /usr/share/eon-greeter/style.css

    if [ -d "${src}/config/chromium" ]; then
        mkdir -p /etc/chromium/policies/managed
        [ -f "${src}/config/chromium/chromium.conf" ] && install -m 0644 "${src}/config/chromium/chromium.conf" /etc/chromium/chromium.conf
        [ -f "${src}/config/chromium/policies.json" ] && install -m 0644 "${src}/config/chromium/policies.json" /etc/chromium/policies/managed/eon-de.json
    fi
    # Migrate existing EON Shell installations from Firefox to Chromium cleanly.
    if command -v apk >/dev/null 2>&1 && apk info -e firefox >/dev/null 2>&1 && ! apk info -e chromium >/dev/null 2>&1; then
        apk add --no-cache chromium >/dev/null 2>&1 && apk del firefox >/dev/null 2>&1 || true
    fi
    [ -f "${src}/config/xdg-desktop-portal/portals.conf" ] && {
        install -m 0644 "${src}/config/xdg-desktop-portal/portals.conf" /usr/share/xdg-desktop-portal/eon-de-portals.conf
        install -m 0644 "${src}/config/xdg-desktop-portal/portals.conf" /usr/share/xdg-desktop-portal/portals.conf
    }
    [ -f "${src}/config/wireplumber/wireplumber.conf.d/51-eon-bluetooth-hfp.conf" ] && \
        install -m 0644 "${src}/config/wireplumber/wireplumber.conf.d/51-eon-bluetooth-hfp.conf" /etc/wireplumber/wireplumber.conf.d/51-eon-bluetooth-hfp.conf
    if [ -d /etc/bluetooth ]; then
        cat > /etc/bluetooth/main.conf <<'EOF'
[General]
ControllerMode = dual
MultiProfile = multiple
FastConnectable = true
PairableTimeout = 0
DiscoverableTimeout = 180
JustWorksRepairing = always
Experimental = true
KernelExperimental = true

[Policy]
AutoEnable = true
ReconnectAttempts = 7
ReconnectIntervals = 1,2,4,8,16,32,64
EOF
        chmod 0644 /etc/bluetooth/main.conf
        cat > /etc/bluetooth/input.conf <<'EOF'
[General]
IdleTimeout = 0
UserspaceHID = true
ClassicBondedOnly = false
LEAutoSecurity = true
EOF
        chmod 0644 /etc/bluetooth/input.conf
        if command -v rc-service >/dev/null 2>&1 && [ -x /etc/init.d/bluetooth ]; then
            rc-service bluetooth restart >/dev/null 2>&1 || rc-service bluetooth start >/dev/null 2>&1 || true
        fi
    fi

    # Allow Flatpak GNOME/GTK apps to read user GTK3/GTK4 window-mode & theme CSS
    if command -v flatpak >/dev/null 2>&1; then
        flatpak override --system --filesystem=xdg-config/gtk-4.0:ro --filesystem=xdg-config/gtk-3.0:ro >/dev/null 2>&1 || true
    fi

    # Sync /etc/skel defaults and safe system styles to user profiles (preserving user accent, wallpaper, dock pins, window mode).
    for cfg_root in /etc/skel/.config /home/*/.config; do
        [ -d "$cfg_root" ] || continue
        mkdir -p "${cfg_root}/labwc" "${cfg_root}/gtk-3.0" "${cfg_root}/gtk-4.0" "${cfg_root}/xdg-desktop-portal" "${cfg_root}/eon-de"
        [ -f "${src}/config/labwc/rc.xml" ] && install -m 0644 "${src}/config/labwc/rc.xml" "${cfg_root}/labwc/rc.xml"
        [ -f "${src}/config/labwc/autostart" ] && install -m 0755 "${src}/config/labwc/autostart" "${cfg_root}/labwc/autostart"
        [ -f "${src}/config/labwc/themerc-override" ] && install -m 0644 "${src}/config/labwc/themerc-override" "${cfg_root}/labwc/themerc-override"
        [ -f "${src}/config/gtk-3.0/gtk.css" ] && install -m 0644 "${src}/config/gtk-3.0/gtk.css" "${cfg_root}/gtk-3.0/gtk.css"
        [ -f "${src}/config/gtk-4.0/gtk.css" ] && install -m 0644 "${src}/config/gtk-4.0/gtk.css" "${cfg_root}/gtk-4.0/gtk.css"
        [ -f "${src}/config/xdg-desktop-portal/portals.conf" ] && install -m 0644 "${src}/config/xdg-desktop-portal/portals.conf" "${cfg_root}/xdg-desktop-portal/portals.conf"
        if [ "$cfg_root" = "/etc/skel/.config" ]; then
            [ -f "${src}/config/gtk-3.0/window-mode.css" ] && install -m 0644 "${src}/config/gtk-3.0/window-mode.css" "${cfg_root}/gtk-3.0/window-mode.css"
            [ -f "${src}/config/gtk-4.0/window-mode.css" ] && install -m 0644 "${src}/config/gtk-4.0/window-mode.css" "${cfg_root}/gtk-4.0/window-mode.css"
            [ -f "${src}/config/gtk-4.0/accent.css" ] && install -m 0644 "${src}/config/gtk-4.0/accent.css" "${cfg_root}/gtk-4.0/accent.css"
            [ -f "${src}/config/eon-de/dock-pins.conf" ] && install -m 0644 "${src}/config/eon-de/dock-pins.conf" "${cfg_root}/eon-de/dock-pins.conf"
            [ -f "${src}/config/mimeapps.list" ] && install -m 0644 "${src}/config/mimeapps.list" "${cfg_root}/mimeapps.list"
        else
            if [ "$(cat "${cfg_root}/eon-de/window-mode" 2>/dev/null || true)" = "standard" ]; then
                cat > "${cfg_root}/gtk-4.0/window-mode.css" <<'EOF_WM4'
/* EON Window Mode: standard (rounded 12px corners + native headerbar buttons) */
:root {
    --window-radius: 12px;
}

window.csd,
window.csd > decoration,
window.eon-settings-window,
window.eon-phone-window {
    --window-radius: 12px;
    border-radius: 12px;
    outline: none;
}

window.csd.tiled,
window.csd.tiled > decoration,
window.csd.maximized,
window.csd.fullscreen,
window.eon-settings-window.maximized,
window.eon-settings-window.fullscreen,
window.eon-phone-window.maximized,
window.eon-phone-window.fullscreen {
    --window-radius: 0px;
    border-radius: 0px;
}

window.csd headerbar windowcontrols,
window.csd headerbar windowcontrols > button,
windowcontrols,
windowcontrols > button {
    min-width: 24px;
    min-height: 24px;
    padding: 2px;
    color: var(--headerbar-fg-color);
    opacity: 1;
}
EOF_WM4
                cat > "${cfg_root}/gtk-3.0/window-mode.css" <<'EOF_WM3'
/* EON Window Mode: standard (rounded 12px corners + native titlebar buttons) */
window.csd,
window.csd decoration {
    border-radius: 12px;
    margin: 0;
}

window.csd.tiled,
window.csd.tiled decoration,
window.csd.maximized,
window.csd.fullscreen {
    border-radius: 0;
    box-shadow: none;
    margin: 0;
}

headerbar button.titlebutton,
.titlebar button.titlebutton {
    min-width: 24px;
    min-height: 24px;
    padding: 2px;
    color: #edf2f7;
    opacity: 1;
}
EOF_WM3
                chmod 0644 "${cfg_root}/gtk-4.0/window-mode.css" "${cfg_root}/gtk-3.0/window-mode.css"
                if [ -f "${cfg_root}/labwc/rc.xml" ]; then
                    sed -i \
                        -e 's|<decoration>server</decoration>|<decoration>client</decoration>|' \
                        -e 's|<cornerRadius>0</cornerRadius>|<cornerRadius>8</cornerRadius>|' \
                        -e '/<windowRule identifier="\*" serverDecoration="yes" \/>/d' \
                        "${cfg_root}/labwc/rc.xml" 2>/dev/null || true
                fi
            else
                [ -f "${src}/config/gtk-3.0/window-mode.css" ] && install -m 0644 "${src}/config/gtk-3.0/window-mode.css" "${cfg_root}/gtk-3.0/window-mode.css"
                [ -f "${src}/config/gtk-4.0/window-mode.css" ] && install -m 0644 "${src}/config/gtk-4.0/window-mode.css" "${cfg_root}/gtk-4.0/window-mode.css"
            fi
            u="$(basename "$(dirname "$cfg_root")")"
            if [ -f "${cfg_root}/eon-de/dock-pins.conf" ]; then
                sed -i 's/^firefox\.desktop$/chromium.desktop/' "${cfg_root}/eon-de/dock-pins.conf" 2>/dev/null || true
            fi
            if [ -f "${cfg_root}/mimeapps.list" ]; then
                sed -i 's/=firefox\.desktop$/=chromium.desktop/' "${cfg_root}/mimeapps.list" 2>/dev/null || true
            fi
            chown -R "${u}:${u}" "${cfg_root}/labwc" "${cfg_root}/gtk-3.0" "${cfg_root}/gtk-4.0" "${cfg_root}/xdg-desktop-portal" "${cfg_root}/eon-de" 2>/dev/null || true
            [ -f "${cfg_root}/mimeapps.list" ] && chown "${u}:${u}" "${cfg_root}/mimeapps.list" 2>/dev/null || true
        fi
    done

    if [ -f "${src}/scripts/debrand-apps.py" ] && command -v python3 >/dev/null 2>&1; then
        python3 "${src}/scripts/debrand-apps.py" /usr/share/applications /usr/share/applications >/dev/null 2>&1 || true
    fi
    command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
    command -v gtk4-update-icon-cache >/dev/null 2>&1 && gtk4-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
    command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || true
}

install_eon_shell_bins_from_dir() {
    dir="$1"
    installed_any=0
    if [ -f "${dir}/eon-frame" ] || [ -f "${dir}/labwc" ]; then
        fsrc="${dir}/eon-frame"
        [ -f "$fsrc" ] || fsrc="${dir}/labwc"
        if atomic_install_bin "$fsrc" /usr/bin/eon-frame; then
            ln -sfn eon-frame /usr/bin/labwc
            NEED_REBOOT=1
            installed_any=1
        fi
    fi
    for b in eon-surface eon-dock eon-control eon-drawer eon-settings eon-phone eon-connect; do
        if [ -f "${dir}/${b}" ]; then
            if atomic_install_bin "${dir}/${b}" "/usr/bin/${b}"; then
                NEED_SHELL_RELOAD=1
                installed_any=1
            fi
        fi
    done
    if [ -f "${dir}/eon-music" ]; then
        if atomic_install_bin "${dir}/eon-music" /usr/bin/eon-music; then
            ln -sfn eon-music /usr/bin/amberol
            installed_any=1
        fi
    fi
    if [ -f "${dir}/amberol.gresource" ]; then
        mkdir -p /usr/share/amberol
        install -m 0644 "${dir}/amberol.gresource" /usr/share/amberol/amberol.gresource
        installed_any=1
    fi
    [ "$installed_any" -eq 1 ]
}

download_verified_ota_bundle() {
    slug="$1"
    tarball_name="$2"
    dest_dir="$3"
    mkdir -p "$dest_dir"
    base_dl="https://github.com/${slug}/releases/download/ota-latest"

    curl -fsSL --connect-timeout 8 --max-time 180 \
        "${base_dl}/${tarball_name}" -o "${dest_dir}/bundle.tar.gz" 2>/dev/null || return 1
    curl -fsSL --connect-timeout 8 --max-time 30 \
        "${base_dl}/${tarball_name}.sha256" -o "${dest_dir}/bundle.sha256" 2>/dev/null || return 1

    exp_sha="$(awk 'NR==1{print $1}' "${dest_dir}/bundle.sha256")"
    act_sha="$(sha256sum "${dest_dir}/bundle.tar.gz" | awk '{print $1}')"
    if [ -z "$exp_sha" ] || [ "$exp_sha" != "$act_sha" ]; then
        log "SHA-256 verification failed for ${tarball_name}."
        return 1
    fi
    mkdir -p "${dest_dir}/unpack"
    tar -xzf "${dest_dir}/bundle.tar.gz" -C "${dest_dir}/unpack" || return 1
    return 0
}

reload_eon_shell_sessions() {
    command -v pgrep >/dev/null 2>&1 || return 0
    for rdir in /run/user/*; do
        [ -d "$rdir" ] || continue
        uid="$(basename "$rdir")"
        uname="$(awk -F: -v u="$uid" '$3 == u { print $1; exit }' /etc/passwd 2>/dev/null || true)"
        [ -n "$uname" ] || continue
        wsock=""
        for cand in "${rdir}"/wayland-*; do
            case "$cand" in *.lock) continue ;; esac
            if [ -S "$cand" ]; then
                wsock="$(basename "$cand")"
                break
            fi
        done
        [ -n "$wsock" ] || continue
        dbus_addr=""
        [ -S "${rdir}/bus" ] && dbus_addr="unix:path=${rdir}/bus"

        for svc in eon-surface eon-dock eon-control eon-drawer eon-connect; do
            if pgrep -u "$uname" -x "$svc" >/dev/null 2>&1; then
                # Terminate old instance(s) cleanly; autostart's Wayland supervisor (running inside
                # the real dbus-run-session) automatically respawns a single updated instance.
                pkill -u "$uname" -x "$svc" >/dev/null 2>&1 || true
            fi
        done
        # Stop legacy text-only clipman watcher now replaced by eon-surface native clipboard service.
        pkill -u "$uname" -f 'clipman store' >/dev/null 2>&1 || true
    done
}

run_eon_shell_update() {
    if [ "$CHECK_ONLY" -eq 1 ]; then
        printf 'EON OS edition            : EON Shell (EON OS 3.0 "Cyan")\n'
        printf 'Installed EONos commit    : %s\n' "${EON_REPO_SHA:-none}"
        if r_os="$(fetch_repo_sha "$REPO_SLUG")"; then
            os_status="up to date"
            if [ "$r_os" != "$EON_REPO_SHA" ] || [ ! -x /usr/bin/eon-secureboot ] || [ ! -x /etc/kernel-hooks.d/90-eon-secureboot.hook ]; then
                os_status="UPDATE AVAILABLE"
            fi
            printf 'GitHub EONos commit       : %s (%s)\n' "$r_os" "$os_status"
        else
            printf 'GitHub EONos commit       : unreachable (offline)\n'
        fi
        printf 'Installed EON Shell commit: %s\n' "${EON_SHELL_SHA:-none}"
        if r_sh="$(fetch_repo_sha "$SHELL_REPO_SLUG")"; then
            printf 'GitHub EON Shell commit   : %s (%s)\n' "$r_sh" "$([ "$r_sh" != "$EON_SHELL_SHA" ] && echo 'UPDATE AVAILABLE' || echo 'up to date')"
        else
            printf 'GitHub EON Shell commit   : unreachable (offline)\n'
        fi
        printf 'Installed EON Connect     : %s\n' "${EON_CONNECT_SHA:-none}"
        if r_co="$(fetch_repo_sha "$CONNECT_REPO_SLUG")"; then
            printf 'GitHub EON Connect        : %s (%s)\n' "$r_co" "$([ "$r_co" != "$EON_CONNECT_SHA" ] && echo 'UPDATE AVAILABLE' || echo 'up to date')"
        fi
        printf 'Installed EON Music       : %s\n' "${EON_MUSIC_SHA:-none}"
        if r_mu="$(fetch_repo_sha "$MUSIC_REPO_SLUG")"; then
            printf 'GitHub EON Music          : %s (%s)\n' "$r_mu" "$([ "$r_mu" != "$EON_MUSIC_SHA" ] && echo 'UPDATE AVAILABLE' || echo 'up to date')"
        fi
        if [ "$SKIP_APK" -eq 0 ] && command -v apk >/dev/null 2>&1; then
            printf '\nAlpine apk pending updates:\n'
            apk upgrade --simulate --available 2>/dev/null || true
        fi
        if [ "$SKIP_FLATPAK" -eq 0 ] && command -v flatpak >/dev/null 2>&1; then
            printf '\nFlatpak pending updates:\n'
            flatpak remote-ls --updates 2>/dev/null || true
        fi
        pause_if_requested
        exit 0
    fi

    mkdir -p /run "$STATE_DIR"
    exec 9>"$LOCK_FILE"
    if ! flock -n 9; then
        log "Another eon-update instance is already running; exiting."
        exit 0
    fi

    WORK_DIR="$(mktemp -d)"
    trap 'rm -rf "$WORK_DIR"' EXIT INT TERM

    UPDATED_ITEMS=""
    NEED_SHELL_RELOAD=0
    NEED_REBOOT=0

    # 1. Optional local prebuilt directory override
    if [ -n "$APPLETS_FROM_DIR" ]; then
        log "Installing local EON Shell binaries from ${APPLETS_FROM_DIR}..."
        if install_eon_shell_bins_from_dir "$APPLETS_FROM_DIR"; then
            UPDATED_ITEMS="${UPDATED_ITEMS} eon-shell(local)"
        fi
    fi

    # 2. Sync base EONos repo (updater self-update, wallpapers, services, OTA timers)
    if r_os="$(fetch_repo_sha "$REPO_SLUG")"; then
        if [ "$FORCE" -eq 1 ] || [ "$r_os" != "$EON_REPO_SHA" ] || [ ! -x /usr/bin/eon-secureboot ] || [ ! -x /etc/kernel-hooks.d/90-eon-secureboot.hook ]; then
            log "Syncing EON OS base scripts (${r_os})..."
            updater_before="$(sha256sum /usr/bin/eon-update 2>/dev/null || true)"
            if curl -fsSL --connect-timeout 8 --max-time 120 "https://codeload.github.com/${REPO_SLUG}/tar.gz/${r_os}" -o "${WORK_DIR}/os.tar.gz"; then
                mkdir -p "${WORK_DIR}/os-src"
                tar -xzf "${WORK_DIR}/os.tar.gz" -C "${WORK_DIR}/os-src" --strip-components=1
                sync_eon_shell_base_from_os_repo "${WORK_DIR}/os-src"
                EON_REPO_SHA="$r_os"
                UPDATED_ITEMS="${UPDATED_ITEMS} base-scripts"
                save_state
                updater_after="$(sha256sum /usr/bin/eon-update 2>/dev/null || true)"
                if [ "$updater_before" != "$updater_after" ] && [ "${EON_UPDATE_REEXEC:-0}" != "1" ] && [ -x /usr/bin/eon-update ]; then
                    log "Reloading updated eon-update immediately..."
                    rm -rf "$WORK_DIR"
                    exec 9>&-
                    set --
                    [ "$AUTO_MODE" -eq 1 ] && set -- "$@" --auto
                    [ "$SKIP_APK" -eq 1 ] && set -- "$@" --no-apk
                    [ "$SKIP_FLATPAK" -eq 1 ] && set -- "$@" --no-flatpak
                    [ "$SKIP_APPLETS" -eq 1 ] && set -- "$@" --no-applets
                    [ "$SKIP_COMP" -eq 1 ] && set -- "$@" --no-compositor
                    [ "$BUILD_COMP" -eq 1 ] && set -- "$@" --build-compositor
                    [ "$NO_RESTART" -eq 1 ] && set -- "$@" --no-restart
                    [ "$PAUSE_END" -eq 1 ] && set -- "$@" --pause
                    [ "$FORCE" -eq 1 ] && set -- "$@" --force
                    [ -n "$APPLETS_FROM_DIR" ] && set -- "$@" --applets-from-dir "$APPLETS_FROM_DIR"
                    EON_UPDATE_REEXEC=1 exec /usr/bin/eon-update "$@"
                fi
            fi
        fi
    fi

    # 3. Sync EON Shell configs, themes, desktop files & prebuilt musl OTA bundle
    if r_sh="$(fetch_repo_sha "$SHELL_REPO_SLUG")"; then
        if [ "$FORCE" -eq 1 ] || [ "$r_sh" != "$EON_SHELL_SHA" ] || [ ! -f /usr/share/eon/videos/eon-shell-overview.mp4 ]; then
            log "Fetching EON Shell snapshot (${r_sh})..."
            if curl -fsSL --connect-timeout 8 --max-time 120 "https://codeload.github.com/${SHELL_REPO_SLUG}/tar.gz/${r_sh}" -o "${WORK_DIR}/shell.tar.gz"; then
                mkdir -p "${WORK_DIR}/shell-src"
                tar -xzf "${WORK_DIR}/shell.tar.gz" -C "${WORK_DIR}/shell-src" --strip-components=1
                sync_eon_shell_files_from_repo "${WORK_DIR}/shell-src"
                EON_WANTED_SHELL_HASH="$(compute_shell_src_hash "${WORK_DIR}/shell-src")"
                EON_SHELL_SHA="$r_sh"
                NEED_SHELL_RELOAD=1
                UPDATED_ITEMS="${UPDATED_ITEMS} shell-configs"
                save_state
            fi
        else
            log "EON Shell configs already at latest commit (${r_sh})."
        fi

        if [ "$SKIP_APPLETS" -eq 0 ] && [ -z "$APPLETS_FROM_DIR" ]; then
            if [ "$FORCE" -eq 1 ] || [ -z "$EON_SHELL_HASH" ] || [ "$EON_WANTED_SHELL_HASH" != "$EON_SHELL_HASH" ]; then
                log "Checking prebuilt EON Shell OTA bundle (ota-latest)..."
                if download_verified_ota_bundle "$SHELL_REPO_SLUG" "eon-shell-x86_64-musl.tar.gz" "${WORK_DIR}/ota-shell"; then
                    b_hash="$(tr -d '[:space:]' < "${WORK_DIR}/ota-shell/unpack/shell-src.sha256" 2>/dev/null || true)"
                    if [ -z "$EON_WANTED_SHELL_HASH" ] || [ -z "$b_hash" ] || [ "$b_hash" = "$EON_WANTED_SHELL_HASH" ] || [ "$FORCE" -eq 1 ]; then
                        if install_eon_shell_bins_from_dir "${WORK_DIR}/ota-shell/unpack"; then
                            EON_SHELL_HASH="${b_hash:-$EON_WANTED_SHELL_HASH}"
                            UPDATED_ITEMS="${UPDATED_ITEMS} eon-shell"
                            save_state
                        fi
                    else
                        log "EON Shell OTA bundle still building on GitHub Actions; will retry automatically."
                    fi
                fi
            fi
        fi
    else
        log "GitHub unreachable (offline); skipping EON Shell sync."
    fi

    # 4. Sync EON Connect prebuilt OTA bundle (verify bundle-commit.txt matches latest commit)
    if [ "$SKIP_APPLETS" -eq 0 ] && [ -z "$APPLETS_FROM_DIR" ]; then
        if r_co="$(fetch_repo_sha "$CONNECT_REPO_SLUG")"; then
            if [ "$FORCE" -eq 1 ] || [ "$r_co" != "$EON_CONNECT_SHA" ]; then
                log "Checking prebuilt EON Connect OTA bundle (ota-latest)..."
                if download_verified_ota_bundle "$CONNECT_REPO_SLUG" "eon-connect-x86_64-musl.tar.gz" "${WORK_DIR}/ota-connect"; then
                    co_commit="$(tr -d '[:space:]' < "${WORK_DIR}/ota-connect/unpack/bundle-commit.txt" 2>/dev/null || true)"
                    if [ "$FORCE" -eq 1 ] || [ -z "$co_commit" ] || [ "$co_commit" = "$r_co" ]; then
                        if install_eon_shell_bins_from_dir "${WORK_DIR}/ota-connect/unpack"; then
                            EON_CONNECT_SHA="$r_co"
                            UPDATED_ITEMS="${UPDATED_ITEMS} eon-connect"
                            save_state
                        fi
                    else
                        log "EON Connect OTA bundle still building on GitHub Actions; will retry automatically."
                    fi
                fi
            fi
        fi
        # 5. Sync EON Music prebuilt OTA bundle (verify bundle-commit.txt matches latest commit)
        if r_mu="$(fetch_repo_sha "$MUSIC_REPO_SLUG")"; then
            if [ "$FORCE" -eq 1 ] || [ "$r_mu" != "$EON_MUSIC_SHA" ]; then
                log "Checking prebuilt EON Music OTA bundle (ota-latest)..."
                if download_verified_ota_bundle "$MUSIC_REPO_SLUG" "eon-music-x86_64-musl.tar.gz" "${WORK_DIR}/ota-music"; then
                    mu_commit="$(tr -d '[:space:]' < "${WORK_DIR}/ota-music/unpack/bundle-commit.txt" 2>/dev/null || true)"
                    if [ "$FORCE" -eq 1 ] || [ -z "$mu_commit" ] || [ "$mu_commit" = "$r_mu" ]; then
                        if install_eon_shell_bins_from_dir "${WORK_DIR}/ota-music/unpack"; then
                            EON_MUSIC_SHA="$r_mu"
                            UPDATED_ITEMS="${UPDATED_ITEMS} eon-music"
                            save_state
                        fi
                    else
                        log "EON Music OTA bundle still building on GitHub Actions; will retry automatically."
                    fi
                fi
            fi
        fi
    fi

    # 6. Alpine Linux apk system package upgrade + initramfs rebuild on kernel upgrade
    if [ "$SKIP_APK" -eq 0 ] && command -v apk >/dev/null 2>&1; then
        # Keep `labwc` pinned to 0.20.3 (matching patched EON Frame commit 873a614 / wlroots0.20)
        # so future upgrades never break ABI or drop incompatible libraries.
        if [ -f /etc/apk/world ] && grep -qx 'labwc' /etc/apk/world; then
            sed -i 's/^labwc$/labwc~0.20.3/' /etc/apk/world
        fi
        kmods_before="$(ls -1 /lib/modules 2>/dev/null | sort | tr '\n' ' ' || true)"
        limine_before="$(sha256sum /usr/share/limine/BOOTX64.EFI /usr/lib/systemd/boot/efi/linuxx64.efi.stub 2>/dev/null || true)"
        log "Checking Alpine apk updates..."
        if apk update >/dev/null 2>&1; then
            apk_sim="$(apk upgrade --simulate --available 2>/dev/null || true)"
            if printf '%s\n' "$apk_sim" | grep -qE 'Upgrading|Installing|Replacing'; then
                log "Upgrading Alpine system packages..."
                EON_UPDATE_RUNNING=1 apk upgrade --available
                # Ensure stock apk `labwc` package never overwrites our patched `eon-frame` symlink.
                if [ -x /usr/bin/eon-frame ]; then
                    ln -sfn eon-frame /usr/bin/labwc
                fi
                UPDATED_ITEMS="${UPDATED_ITEMS} apk-packages"
                kmods_after="$(ls -1 /lib/modules 2>/dev/null | sort | tr '\n' ' ' || true)"
                limine_after="$(sha256sum /usr/share/limine/BOOTX64.EFI /usr/lib/systemd/boot/efi/linuxx64.efi.stub 2>/dev/null || true)"
                sb_need_sync=0
                if [ "$kmods_before" != "$kmods_after" ] && [ -x /usr/share/mkinitfs/initramfs-eon-disk ]; then
                    latest_kver="$(ls -1t /lib/modules 2>/dev/null | head -n 1 || true)"
                    if [ -n "$latest_kver" ]; then
                        log "Kernel updated to ${latest_kver}; regenerating /boot/initramfs-lts..."
                        mkinitfs -C zstd \
                            -c /etc/mkinitfs/mkinitfs.conf \
                            -i /usr/share/mkinitfs/initramfs-eon-disk \
                            -o /boot/initramfs-lts \
                            "$latest_kver"
                        sb_need_sync=1
                        NEED_REBOOT=1
                    fi
                fi
                if [ "$limine_before" != "$limine_after" ]; then
                    sb_need_sync=1
                fi
                if [ "$sb_need_sync" -eq 1 ] && [ -x /usr/bin/eon-secureboot ]; then
                    /usr/bin/eon-secureboot sync --if-enabled || log "WARNING: Secure Boot re-sign failed — run 'eon-secureboot sync' before rebooting."
                fi
            else
                log "Alpine packages are up to date."
            fi
        fi
        if [ -x /usr/bin/eon-frame ]; then
            ln -sfn eon-frame /usr/bin/labwc
        fi
    fi

    # 7. Flatpak application updates
    if [ "$SKIP_FLATPAK" -eq 0 ] && command -v flatpak >/dev/null 2>&1; then
        log "Checking Flatpak updates..."
        if flatpak remote-ls --updates 2>/dev/null | grep -q .; then
            flatpak update -y --noninteractive || true
            UPDATED_ITEMS="${UPDATED_ITEMS} flatpak"
        fi
    fi

    # 8. Hot-reload updated EON Shell daemons
    if [ "$NEED_SHELL_RELOAD" -eq 1 ] && [ "$NO_RESTART" -eq 0 ]; then
        log "Reloading EON Shell daemons..."
        reload_eon_shell_sessions
    fi

    if [ -n "$UPDATED_ITEMS" ]; then
        log "Updated:${UPDATED_ITEMS}"
        if [ "$NEED_REBOOT" -eq 1 ]; then
            notify_desktop "EON OS оновлено" "Оновлено систему (${UPDATED_ITEMS}). Перезавантажте ПК для застосування змін ядра або композитора."
        else
            notify_desktop "EON OS оновлено" "Встановлено оновлення:${UPDATED_ITEMS}."
        fi
    else
        log "Everything is up to date."
    fi

    pause_if_requested
    exit 0
}

run_notify_check() {
    mkdir -p /run "$STATE_DIR" 2>/dev/null || true
    if [ -w /run ]; then
        exec 9>"$LOCK_FILE"
        if ! flock -n 9; then
            exit 0
        fi
    fi

    pending=""
    add_pending() {
        item="$1"
        if [ -n "$pending" ]; then
            pending="${pending}, ${item}"
        else
            pending="${item}"
        fi
    }

    if is_eon_shell_edition; then
        if r_os="$(fetch_repo_sha "$REPO_SLUG")" && [ "$r_os" != "$EON_REPO_SHA" ]; then
            add_pending "EON OS"
        fi
        if r_sh="$(fetch_repo_sha "$SHELL_REPO_SLUG")" && [ "$r_sh" != "$EON_SHELL_SHA" ]; then
            add_pending "EON Shell"
        fi
        if r_co="$(fetch_repo_sha "$CONNECT_REPO_SLUG")" && [ "$r_co" != "$EON_CONNECT_SHA" ]; then
            add_pending "EON Connect"
        fi
        if r_mu="$(fetch_repo_sha "$MUSIC_REPO_SLUG")" && [ "$r_mu" != "$EON_MUSIC_SHA" ]; then
            add_pending "EON Music"
        fi
    else
        if r_os="$(fetch_remote_sha)" && [ "$r_os" != "$EON_REPO_SHA" ]; then
            add_pending "EON OS"
        fi
    fi

    if [ "$SKIP_APK" -eq 0 ] && command -v apk >/dev/null 2>&1; then
        if [ "$(id -u)" -eq 0 ]; then
            apk update >/dev/null 2>&1 || true
        fi
        if apk upgrade --simulate --available 2>/dev/null | grep -qE 'Upgrading|Installing|Replacing'; then
            add_pending "Alpine"
        fi
    fi

    if [ "$SKIP_FLATPAK" -eq 0 ] && command -v flatpak >/dev/null 2>&1; then
        if flatpak remote-ls --updates 2>/dev/null | grep -q .; then
            add_pending "Flatpak"
        fi
    fi

    if [ -n "$pending" ]; then
        notify_desktop "EON OS Update Available" "Доступне щомісячне оновлення системи (${pending}). Відкрийте Налаштування → Про систему для встановлення."
    fi
    exit 0
}

load_state

if [ "$NOTIFY_ONLY" -eq 1 ]; then
    run_notify_check
fi

if is_eon_shell_edition; then
    run_eon_shell_update
fi

if [ "$CHECK_ONLY" -eq 1 ]; then
    printf 'Installed Eon repo commit : %s\n' "${EON_REPO_SHA:-none}"
    if remote_sha="$(fetch_remote_sha)"; then
        printf 'GitHub %s commit      : %s\n' "$BRANCH" "$remote_sha"
        if [ "$remote_sha" != "$EON_REPO_SHA" ]; then
            printf 'GitHub OTA status         : UPDATE AVAILABLE\n'
        else
            printf 'GitHub OTA status         : up to date\n'
        fi
    else
        printf 'GitHub OTA status         : unreachable (offline)\n'
    fi
    if [ "$SKIP_APK" -eq 0 ] && command -v apk >/dev/null 2>&1; then
        printf '\nAlpine apk pending updates:\n'
        apk upgrade --simulate --available 2>/dev/null || true
    fi
    if [ "$SKIP_FLATPAK" -eq 0 ] && command -v flatpak >/dev/null 2>&1; then
        printf '\nFlatpak pending updates:\n'
        flatpak remote-ls --updates 2>/dev/null || true
    fi
    pause_if_requested
    exit 0
fi

# Prevent overlapping cron / dispatcher / manual update runs.
mkdir -p /run "$STATE_DIR"
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    log "Another eon-update instance is already running; exiting."
    exit 0
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT INT TERM

UPDATED_ITEMS=""
NEED_PANEL_RELOAD=0
NEED_REBOOT=0

# 1. Manual local prebuilt applet override if supplied explicitly
if [ -n "$APPLETS_FROM_DIR" ] && [ "$SKIP_APPLETS" -eq 0 ]; then
    log "Installing prebuilt applets from ${APPLETS_FROM_DIR}..."
    /usr/bin/eon-update-applets --from-dir "$APPLETS_FROM_DIR" --no-restart
    NEED_PANEL_RELOAD=1
    UPDATED_ITEMS="${UPDATED_ITEMS} applets(local)"
fi

# 2. Fetch and sync latest GitHub repository components
if remote_sha="$(fetch_remote_sha)"; then
    need_repo_sync=0
    [ "$FORCE" -eq 1 ] && need_repo_sync=1
    [ "$remote_sha" != "$EON_REPO_SHA" ] && need_repo_sync=1

    # Also wake up if applets build finished later in CI than the repo commit.
    if [ "$need_repo_sync" -eq 0 ] && [ "$SKIP_APPLETS" -eq 0 ] && [ -n "$EON_APPLETS_HASH" ]; then
        :
    fi

    tar_url="https://codeload.github.com/${REPO_SLUG}/tar.gz/${remote_sha}"
    if [ "$need_repo_sync" -eq 1 ]; then
        log "Fetching GitHub snapshot (${remote_sha})..."
        if curl -fsSL --connect-timeout 8 --max-time 120 "$tar_url" -o "${WORK_DIR}/repo.tar.gz"; then
            mkdir -p "${WORK_DIR}/src"
            tar -xzf "${WORK_DIR}/repo.tar.gz" -C "${WORK_DIR}/src" --strip-components=1
            SRC_DIR="${WORK_DIR}/src"

            new_cfg_hash="$(compute_config_hash "$SRC_DIR")"
            new_app_hash="$(compute_applets_hash "$SRC_DIR")"
            new_comp_hash="$(compute_comp_hash "$SRC_DIR")"

            log "Syncing Eon OS system scripts, desktop files, icons, and COSMIC presets..."
            sync_system_files_from_repo "$SRC_DIR"
            if [ -f "${SRC_DIR}/patches/cosmic-comp-smooth-animations.patch" ]; then
                mkdir -p /usr/share/eon/patches
                install -m 0644 "${SRC_DIR}/patches/cosmic-comp-smooth-animations.patch" /usr/share/eon/patches/cosmic-comp-smooth-animations.patch
            fi
            if [ "$new_cfg_hash" != "$EON_CONFIG_HASH" ]; then
                NEED_PANEL_RELOAD=1
                UPDATED_ITEMS="${UPDATED_ITEMS} configs"
            else
                UPDATED_ITEMS="${UPDATED_ITEMS} scripts"
            fi
            EON_REPO_SHA="$remote_sha"
            EON_CONFIG_HASH="$new_cfg_hash"
            EON_WANTED_APPLETS_HASH="$new_app_hash"
            [ -n "$new_comp_hash" ] && EON_WANTED_COMP_HASH="$new_comp_hash"
            save_state
        else
            log "Failed to download GitHub archive; continuing with package checks."
        fi
    else
        log "GitHub components already at latest commit (${remote_sha})."
    fi

    if [ "$SKIP_APPLETS" -eq 0 ] && [ -z "$APPLETS_FROM_DIR" ]; then
        if [ "$EON_WANTED_APPLETS_HASH" != "$EON_APPLETS_HASH" ] || [ ! -x /usr/bin/eon-applet-hub ] || [ "$FORCE" -eq 1 ]; then
            rc=0
            install_prebuilt_ota_applets "$EON_WANTED_APPLETS_HASH" || rc=$?
            if [ "$rc" -eq 0 ]; then
                EON_APPLETS_HASH="$EON_WANTED_APPLETS_HASH"
                NEED_PANEL_RELOAD=1
                UPDATED_ITEMS="${UPDATED_ITEMS} applets"
                save_state
            elif [ "$AUTO_MODE" -eq 0 ]; then
                log "Falling back to local Cargo build for updated applets..."
                if /usr/bin/eon-update-applets --repo "$REPO_URL" --branch "$BRANCH" --no-restart; then
                    EON_APPLETS_HASH="$EON_WANTED_APPLETS_HASH"
                    NEED_PANEL_RELOAD=1
                    UPDATED_ITEMS="${UPDATED_ITEMS} applets(built)"
                    save_state
                fi
            else
                log "Prebuilt OTA bundle not yet ready for commit ${remote_sha}; keeping pending until CI completes."
                notify_desktop "Eon OS Update Ready" "Оновлення коду віджетів доступне. Запустіть eon-update або дочекайтесь OTA-збірки."
            fi
        fi
    fi

    if [ "$SKIP_COMP" -eq 0 ] && [ -n "$EON_WANTED_COMP_HASH" ]; then
        if [ "$EON_WANTED_COMP_HASH" != "$EON_COMP_HASH" ] || [ ! -x /usr/local/bin/cosmic-comp ] || [ "$FORCE" -eq 1 ]; then
            comp_rc=0
            install_prebuilt_ota_comp "$EON_WANTED_COMP_HASH" || comp_rc=$?
            if [ "$comp_rc" -eq 0 ]; then
                EON_COMP_HASH="$EON_WANTED_COMP_HASH"
                NEED_REBOOT=1
                UPDATED_ITEMS="${UPDATED_ITEMS} cosmic-comp"
                save_state
            elif [ "$BUILD_COMP" -eq 1 ] && [ -f /usr/share/eon/patches/cosmic-comp-smooth-animations.patch ]; then
                if build_patched_comp_local /usr/share/eon/patches/cosmic-comp-smooth-animations.patch; then
                    EON_COMP_HASH="$EON_WANTED_COMP_HASH"
                    NEED_REBOOT=1
                    UPDATED_ITEMS="${UPDATED_ITEMS} cosmic-comp(built)"
                    save_state
                fi
            else
                log "Prebuilt patched cosmic-comp OTA bundle not yet available (use --build-compositor to compile locally)."
            fi
        fi
    fi
else
    log "GitHub unreachable (offline); skipping remote repo sync."
fi

# 3. Alpine Linux apk system package upgrade (only in interactive mode or when online)
if [ "$SKIP_APK" -eq 0 ] && command -v apk >/dev/null 2>&1; then
    kmods_before="$(ls -1 /lib/modules 2>/dev/null | sort | tr '\n' ' ' || true)"
    limine_before="$(sha256sum /usr/share/limine/BOOTX64.EFI /usr/lib/systemd/boot/efi/linuxx64.efi.stub 2>/dev/null || true)"
    log "Checking Alpine apk updates..."
    if apk update >/dev/null 2>&1; then
        apk_sim="$(apk upgrade --simulate --available 2>/dev/null || true)"
        if printf '%s\n' "$apk_sim" | grep -qE 'Upgrading|Installing|Replacing'; then
            log "Upgrading Alpine system packages..."
            EON_UPDATE_RUNNING=1 apk upgrade --available
            UPDATED_ITEMS="${UPDATED_ITEMS} apk-packages"
            kmods_after="$(ls -1 /lib/modules 2>/dev/null | sort | tr '\n' ' ' || true)"
            limine_after="$(sha256sum /usr/share/limine/BOOTX64.EFI /usr/lib/systemd/boot/efi/linuxx64.efi.stub 2>/dev/null || true)"
            sb_need_sync=0
            if [ "$kmods_before" != "$kmods_after" ] && [ -x /usr/share/mkinitfs/initramfs-eon-disk ]; then
                latest_kver="$(ls -1t /lib/modules 2>/dev/null | head -n 1 || true)"
                if [ -n "$latest_kver" ]; then
                    log "Kernel updated to ${latest_kver}; regenerating /boot/initramfs-lts..."
                    mkinitfs -C zstd \
                        -c /etc/mkinitfs/mkinitfs.conf \
                        -i /usr/share/mkinitfs/initramfs-eon-disk \
                        -o /boot/initramfs-lts \
                        "$latest_kver"
                    sb_need_sync=1
                    NEED_REBOOT=1
                fi
            fi
            if [ "$limine_before" != "$limine_after" ]; then
                sb_need_sync=1
            fi
            if [ "$sb_need_sync" -eq 1 ] && [ -x /usr/bin/eon-secureboot ]; then
                /usr/bin/eon-secureboot sync --if-enabled || log "WARNING: Secure Boot re-sign failed — run 'eon-secureboot sync' before rebooting."
            fi
        else
            log "Alpine packages are up to date."
        fi
    fi
fi

# 4. Flatpak application updates
if [ "$SKIP_FLATPAK" -eq 0 ] && command -v flatpak >/dev/null 2>&1; then
    log "Checking Flatpak updates..."
    if flatpak remote-ls --updates 2>/dev/null | grep -q .; then
        flatpak update -y --noninteractive || true
        UPDATED_ITEMS="${UPDATED_ITEMS} flatpak"
    fi
fi

if [ "$NEED_PANEL_RELOAD" -eq 1 ] && [ "$NO_RESTART" -eq 0 ] && command -v pkill >/dev/null 2>&1; then
    if pgrep -x cosmic-panel >/dev/null 2>&1; then
        log "Restarting cosmic-panel to apply updated applets and sizing..."
        pkill -x cosmic-panel || true
    fi
fi

# Replace any in-session stock cosmic-greeter locker daemon with eon-greeter --locker.
if [ "$NO_RESTART" -eq 0 ] && [ -L /usr/local/bin/cosmic-greeter ] && command -v pkill >/dev/null 2>&1; then
    for _home in /home/*; do
        [ -d "$_home" ] || continue
        _u="$(basename "$_home")"
        if pgrep -u "$_u" -x cosmic-greeter >/dev/null 2>&1; then
            log "Reloading in-session locker for ${_u} to switch to eon-greeter..."
            pkill -u "$_u" -x cosmic-greeter || true
        fi
    done
fi

if [ -n "$UPDATED_ITEMS" ]; then
    log "Updated:${UPDATED_ITEMS}"
    if [ "$NEED_REBOOT" -eq 1 ]; then
        notify_desktop "Eon OS оновлено" "Оновлено ядро та компоненти (${UPDATED_ITEMS}). Перезавантажте ПК для нового ядра."
    else
        notify_desktop "Eon OS оновлено" "Встановлено оновлення:${UPDATED_ITEMS}. Для змін курсора перезайдіть у сесію."
    fi
else
    log "Everything is up to date."
fi

pause_if_requested
