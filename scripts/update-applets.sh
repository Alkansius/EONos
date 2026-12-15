#!/bin/sh
# Eon OS in-place applet updater for installed Alpine Linux (musl) systems.
# Rebuilds or installs eon-applet-hub / eon-applet-drawer, updates desktop
# metadata (e.g. X-HostWaylandDisplay=true for keyboard layout sync), applies
# Breeze 20px cursor theme (fixing size and window resize cursors) + 10% larger
# panel sizing, and reloads cosmic-panel without needing to reinstall the OS.

set -eu

REPO_URL="https://github.com/Alkansius/EONos.git"
BRANCH="main"
FROM_DIR=""
JOBS=""
NO_RESTART=0
SKIP_CURSOR=0
FORCE=0

usage() {
    cat <<'EOF'
Usage: eon-update-applets [OPTIONS]

Update Eon OS COSMIC panel applets (eon-applet-hub, eon-applet-drawer),
desktop integration, and cursor/panel defaults on an installed Eon OS system.

Options:
  --from-dir <DIR>   Install prebuilt Alpine musl binaries from DIR instead
                     of compiling on this machine (recommended for low-power CPUs).
  --repo <URL>       Git repository URL (default: https://github.com/Alkansius/EONos.git)
  --branch <NAME>    Git branch or tag to build from (default: main)
  --jobs <N>         Limit parallel cargo jobs during native build
  --skip-cursor      Do not modify cursor theme/size or panel size settings
  --no-restart       Do not restart cosmic-panel after updating
  --force            Skip the /etc/alpine-release OS safety check
  -h, --help         Show this help message and exit

Examples:
  # Update directly on your installed Eon OS laptop:
  eon-update-applets

  # Fast install from prebuilt Alpine musl binaries (e.g. build/applets-bin):
  eon-update-applets --from-dir /tmp/applets-bin
EOF
}

log() {
    printf '[eon-update-applets] %s\n' "$*"
}

die() {
    printf '[eon-update-applets] ERROR: %s\n' "$*" >&2
    exit 1
}

while [ $# -gt 0 ]; do
    case "$1" in
        --from-dir)
            [ $# -ge 2 ] || die "--from-dir requires a directory path"
            FROM_DIR="$2"
            shift 2
            ;;
        --repo)
            [ $# -ge 2 ] || die "--repo requires a URL"
            REPO_URL="$2"
            shift 2
            ;;
        --branch)
            [ $# -ge 2 ] || die "--branch requires a branch name"
            BRANCH="$2"
            shift 2
            ;;
        --jobs)
            [ $# -ge 2 ] || die "--jobs requires an integer"
            case "$2" in
                ''|*[!0-9]*) die "--jobs must be a positive integer" ;;
                0) die "--jobs must be >= 1" ;;
            esac
            JOBS="$2"
            shift 2
            ;;
        --skip-cursor)
            SKIP_CURSOR=1
            shift
            ;;
        --no-restart)
            NO_RESTART=1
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

if [ "$FORCE" -ne 1 ] && [ ! -f /etc/alpine-release ]; then
    die "This updater targets installed Eon OS / Alpine Linux systems (/etc/alpine-release not found). Pass --force to override."
fi

if [ "$(id -u)" -eq 0 ]; then
    SUDO=""
elif command -v doas >/dev/null 2>&1; then
    SUDO="doas"
elif command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
else
    die "Root privileges required (install/configure doas or sudo, or run as root)."
fi

run_priv() {
    if [ -n "$SUDO" ]; then
        "$SUDO" "$@"
    else
        "$@"
    fi
}

check_not_glibc_binary() {
    bin_path="$1"
    if LC_ALL=C tr -cd '\n -~' < "$bin_path" | grep -Fq 'ld-linux-x86-64.so.2'; then
        die "'$bin_path' is dynamically linked against glibc, not Alpine musl. Rebuild inside Alpine or copy musl binaries from build/applets-bin/."
    fi
}

install_desktop_file() {
    src_file="$1"
    dst_file="$2"
    run_priv install -m 0644 "$src_file" "$dst_file"
}

fetch_raw_file() {
    rel_path="$1"
    out_path="$2"
    raw_url="https://raw.githubusercontent.com/Alkansius/EONos/${BRANCH}/${rel_path}"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$raw_url" -o "$out_path"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$out_path" "$raw_url"
    else
        return 1
    fi
}

ensure_host_wayland_flag() {
    desktop_path="/usr/share/applications/org.eonos.AppletHub.desktop"
    [ -f "$desktop_path" ] || return 0
    if grep -q '^X-HostWaylandDisplay=' "$desktop_path"; then
        return 0
    fi
    tmp_desktop="${WORK_DIR}/org.eonos.AppletHub.desktop"
    if grep -q '^X-CosmicHoverPopup=' "$desktop_path"; then
        awk '{print} /^X-CosmicHoverPopup=/{print "X-HostWaylandDisplay=true"}' "$desktop_path" > "$tmp_desktop"
    else
        cat "$desktop_path" > "$tmp_desktop"
        printf 'X-HostWaylandDisplay=true\n' >> "$tmp_desktop"
    fi
    run_priv install -m 0644 "$tmp_desktop" "$desktop_path"
}

write_cosmic_key_file() {
    base_dir="$1"
    rel_key="$2"
    val="$3"
    owner_user="${4:-}"
    target_path="${base_dir}/${rel_key}"
    run_priv mkdir -p "$(dirname "$target_path")"
    tmp_ron="${WORK_DIR}/ron_val"
    printf '%s\n' "$val" > "$tmp_ron"
    run_priv install -m 0644 "$tmp_ron" "$target_path"
    if [ -n "$owner_user" ]; then
        run_priv chown -R "${owner_user}:${owner_user}" "$base_dir" 2>/dev/null || true
    fi
}

apply_cursor_and_panel_defaults() {
    if [ ! -d /usr/share/icons/breeze_cursors/cursors ]; then
        log "Installing scalable cursor theme (breeze-cursors) for 20px size and window resize cursors..."
        run_priv apk add --no-cache breeze-cursors
    fi

    tmp_idx="${WORK_DIR}/default_index.theme"
    printf '[Icon Theme]\nInherits=breeze_cursors\n' > "$tmp_idx"
    run_priv mkdir -p /usr/share/icons/default
    run_priv install -m 0644 "$tmp_idx" /usr/share/icons/default/index.theme

    for gtk_ver in gtk-3.0 gtk-4.0; do
        ini="/etc/xdg/${gtk_ver}/settings.ini"
        if [ -f "$ini" ]; then
            awk '
                !/^gtk-cursor-theme-name=/ && !/^gtk-cursor-theme-size=/ { print }
            ' "$ini" > "${WORK_DIR}/gtk_ini"
            printf 'gtk-cursor-theme-name=breeze_cursors\ngtk-cursor-theme-size=20\n' >> "${WORK_DIR}/gtk_ini"
            run_priv install -m 0644 "${WORK_DIR}/gtk_ini" "$ini"
        fi
    done

    wrap="/usr/libexec/eon-start-cosmic"
    if [ -f "$wrap" ] && ! grep -q 'XCURSOR_THEME=' "$wrap"; then
        awk '
            /exec \/usr\/bin\/start-cosmic/ {
                print "export XCURSOR_THEME=\"${XCURSOR_THEME:-breeze_cursors}\""
                print "export XCURSOR_SIZE=\"${XCURSOR_SIZE:-20}\""
            }
            { print }
        ' "$wrap" > "${WORK_DIR}/eon-start-cosmic"
        run_priv install -m 0755 "${WORK_DIR}/eon-start-cosmic" "$wrap"
    fi

    for cfg_root in /usr/share/cosmic /etc/skel/.config/cosmic; do
        [ -d "$cfg_root" ] || continue
        write_cosmic_key_file "$cfg_root" "com.system76.CosmicComp/v1/cursor_size" "Some(20)"
        write_cosmic_key_file "$cfg_root" "com.system76.CosmicPanel.Panel/v1/size" "Custom(64)"
        for th in CosmicTheme.Dark CosmicTheme.Dark.Builder CosmicTheme.Light CosmicTheme.Light.Builder; do
            write_cosmic_key_file "$cfg_root" "com.system76.${th}/v2/cursor_theme" 'Some("breeze_cursors")'
        done
    done

    if [ -d /var/lib/cosmic-greeter/.config/cosmic ]; then
        write_cosmic_key_file /var/lib/cosmic-greeter/.config/cosmic "com.system76.CosmicComp/v1/cursor_size" "Some(20)" "cosmic-greeter"
        for th in CosmicTheme.Dark CosmicTheme.Dark.Builder CosmicTheme.Light CosmicTheme.Light.Builder; do
            write_cosmic_key_file /var/lib/cosmic-greeter/.config/cosmic "com.system76.${th}/v2/cursor_theme" 'Some("breeze_cursors")' "cosmic-greeter"
        done
    fi

    for home_dir in /home/*; do
        [ -d "$home_dir/.config/cosmic" ] || continue
        u="$(basename "$home_dir")"
        write_cosmic_key_file "$home_dir/.config/cosmic" "com.system76.CosmicComp/v1/cursor_size" "Some(20)" "$u"
        write_cosmic_key_file "$home_dir/.config/cosmic" "com.system76.CosmicPanel.Panel/v1/size" "Custom(64)" "$u"
        for th in CosmicTheme.Dark CosmicTheme.Dark.Builder CosmicTheme.Light CosmicTheme.Light.Builder; do
            write_cosmic_key_file "$home_dir/.config/cosmic" "com.system76.${th}/v2/cursor_theme" 'Some("breeze_cursors")' "$u"
        done
    done
}

dir_is_exec() {
    cand="$1"
    [ -d "$cand" ] || return 1
    probe="${cand}/.eon-exec-test.$$"
    printf '#!/bin/sh\nexit 0\n' > "$probe" 2>/dev/null || return 1
    chmod 0700 "$probe" 2>/dev/null || { rm -f "$probe"; return 1; }
    "$probe" >/dev/null 2>&1
    probe_rc=$?
    rm -f "$probe"
    return "$probe_rc"
}

create_exec_workdir() {
    for base in /var/tmp "${TMPDIR:-/tmp}"; do
        [ -d "$base" ] || continue
        wd="$(mktemp -d "${base}/eon-applets.XXXXXX" 2>/dev/null || true)"
        if [ -n "$wd" ]; then
            if dir_is_exec "$wd"; then
                printf '%s\n' "$wd"
                return 0
            fi
            rm -rf "$wd" 2>/dev/null || true
        fi
    done

    run_priv mkdir -p /var/cache/eon-applets-build
    wd="$(run_priv mktemp -d /var/cache/eon-applets-build/work.XXXXXX)"
    run_priv chown "$(id -u):$(id -g)" "$wd"
    run_priv chmod 0755 "$wd"
    dir_is_exec "$wd" || die "No executable temporary directory available for Cargo build"
    printf '%s\n' "$wd"
}

WORK_DIR="$(create_exec_workdir)"
INSTALLED_BUILD_DEPS=0

cleanup() {
    rc=$?
    if [ "$INSTALLED_BUILD_DEPS" -eq 1 ]; then
        log "Cleaning up temporary Rust build packages (.eon-applets-build)..."
        run_priv apk del .eon-applets-build >/dev/null 2>&1 || true
    fi
    rm -rf "$WORK_DIR" 2>/dev/null || run_priv rm -rf "$WORK_DIR" 2>/dev/null || true
    exit "$rc"
}
trap cleanup EXIT INT TERM

SCRIPT_PATH="$0"
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$SCRIPT_PATH")" 2>/dev/null && pwd || pwd)"

REPO_LOCAL=""
if [ -f "${SCRIPT_DIR}/../applets/Cargo.toml" ]; then
    REPO_LOCAL="$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)"
elif [ -f "${PWD}/applets/Cargo.toml" ]; then
    REPO_LOCAL="$PWD"
fi

HUB_BIN=""
DRAWER_BIN=""
HUB_DESKTOP=""
DRAWER_DESKTOP=""
DRAWER_ICON=""

if [ -n "$FROM_DIR" ]; then
    [ -d "$FROM_DIR" ] || die "Directory not found: $FROM_DIR"
    [ -f "${FROM_DIR}/eon-applet-hub" ] || die "Missing ${FROM_DIR}/eon-applet-hub"
    check_not_glibc_binary "${FROM_DIR}/eon-applet-hub"
    HUB_BIN="${FROM_DIR}/eon-applet-hub"

    if [ -f "${FROM_DIR}/eon-applet-drawer" ]; then
        check_not_glibc_binary "${FROM_DIR}/eon-applet-drawer"
        DRAWER_BIN="${FROM_DIR}/eon-applet-drawer"
    fi

    for d in "$FROM_DIR" "${REPO_LOCAL:+${REPO_LOCAL}/applets/desktop}"; do
        [ -n "$d" ] || continue
        [ -z "$HUB_DESKTOP" ] && [ -f "${d}/org.eonos.AppletHub.desktop" ] && HUB_DESKTOP="${d}/org.eonos.AppletHub.desktop"
        [ -z "$DRAWER_DESKTOP" ] && [ -f "${d}/org.eonos.AppletDrawer.desktop" ] && DRAWER_DESKTOP="${d}/org.eonos.AppletDrawer.desktop"
    done

    for d in "$FROM_DIR" "${REPO_LOCAL:+${REPO_LOCAL}/assets}"; do
        [ -n "$d" ] || continue
        [ -z "$DRAWER_ICON" ] && [ -f "${d}/eon-apps-button.png" ] && DRAWER_ICON="${d}/eon-apps-button.png"
    done

    if [ -z "$HUB_DESKTOP" ]; then
        if fetch_raw_file "applets/desktop/org.eonos.AppletHub.desktop" "${WORK_DIR}/org.eonos.AppletHub.desktop" 2>/dev/null; then
            HUB_DESKTOP="${WORK_DIR}/org.eonos.AppletHub.desktop"
        fi
    fi
else
    SRC_ROOT=""
    if [ -n "$REPO_LOCAL" ] && [ "$REPO_URL" = "https://github.com/Alkansius/EONos.git" ] && [ "$BRANCH" = "main" ]; then
        log "Using local repository source at ${REPO_LOCAL}"
        SRC_ROOT="$REPO_LOCAL"
    else
        command -v git >/dev/null 2>&1 || {
            log "Installing temporary build dependencies (including git)..."
            run_priv apk add --no-cache --virtual .eon-applets-build \
                cargo rust pkgconf musl-dev libxkbcommon-dev wayland-dev \
                dbus-dev eudev-dev expat-dev ca-certificates git
            INSTALLED_BUILD_DEPS=1
        }
        log "Cloning ${REPO_URL} (${BRANCH})..."
        git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "${WORK_DIR}/repo"
        SRC_ROOT="${WORK_DIR}/repo"
    fi

    if [ "$INSTALLED_BUILD_DEPS" -eq 0 ]; then
        log "Installing temporary Rust build dependencies (.eon-applets-build)..."
        run_priv apk add --no-cache --virtual .eon-applets-build \
            cargo rust pkgconf musl-dev libxkbcommon-dev wayland-dev \
            dbus-dev eudev-dev expat-dev ca-certificates git
        INSTALLED_BUILD_DEPS=1
    fi

    log "Building release applets on Alpine musl..."
    CARGO_DIR="${WORK_DIR}/cargo-home"
    TARGET_DIR="${WORK_DIR}/target"
    BUILD_TMP_DIR="${WORK_DIR}/tmp"
    mkdir -p "$CARGO_DIR" "$TARGET_DIR" "$BUILD_TMP_DIR"

    if [ -n "$JOBS" ]; then
        TMPDIR="$BUILD_TMP_DIR" CARGO_HOME="$CARGO_DIR" CARGO_TARGET_DIR="$TARGET_DIR" CARGO_NET_GIT_FETCH_WITH_CLI=true \
            cargo build --release --locked -j "$JOBS" --manifest-path "${SRC_ROOT}/applets/Cargo.toml"
    else
        TMPDIR="$BUILD_TMP_DIR" CARGO_HOME="$CARGO_DIR" CARGO_TARGET_DIR="$TARGET_DIR" CARGO_NET_GIT_FETCH_WITH_CLI=true \
            cargo build --release --locked --manifest-path "${SRC_ROOT}/applets/Cargo.toml"
    fi

    HUB_BIN="${TARGET_DIR}/release/eon-applet-hub"
    DRAWER_BIN="${TARGET_DIR}/release/eon-applet-drawer"
    HUB_DESKTOP="${SRC_ROOT}/applets/desktop/org.eonos.AppletHub.desktop"
    DRAWER_DESKTOP="${SRC_ROOT}/applets/desktop/org.eonos.AppletDrawer.desktop"
    DRAWER_ICON="${SRC_ROOT}/assets/eon-apps-button.png"
fi

log "Installing updated applets into /usr..."
run_priv mkdir -p /usr/bin /usr/share/applications /usr/share/icons/hicolor/128x128/apps
run_priv install -m 0755 "$HUB_BIN" /usr/bin/eon-applet-hub.new
run_priv mv -f /usr/bin/eon-applet-hub.new /usr/bin/eon-applet-hub
if [ -n "$DRAWER_BIN" ] && [ -f "$DRAWER_BIN" ]; then
    run_priv install -m 0755 "$DRAWER_BIN" /usr/bin/eon-applet-drawer.new
    run_priv mv -f /usr/bin/eon-applet-drawer.new /usr/bin/eon-applet-drawer
fi

if [ -n "$HUB_DESKTOP" ] && [ -f "$HUB_DESKTOP" ]; then
    install_desktop_file "$HUB_DESKTOP" /usr/share/applications/org.eonos.AppletHub.desktop
fi
ensure_host_wayland_flag

if [ -n "$DRAWER_DESKTOP" ] && [ -f "$DRAWER_DESKTOP" ]; then
    install_desktop_file "$DRAWER_DESKTOP" /usr/share/applications/org.eonos.AppletDrawer.desktop
fi
if [ -n "$DRAWER_ICON" ] && [ -f "$DRAWER_ICON" ]; then
    run_priv install -m 0644 "$DRAWER_ICON" /usr/share/icons/hicolor/128x128/apps/org.eonos.AppletDrawer.png
fi

if [ "$SKIP_CURSOR" -eq 0 ]; then
    apply_cursor_and_panel_defaults
fi

run_priv gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || true

if [ "$NO_RESTART" -eq 0 ] && command -v pkill >/dev/null 2>&1; then
    if pgrep -x cosmic-panel >/dev/null 2>&1; then
        log "Restarting cosmic-panel to pick up updated applets and sizing..."
        pkill -x cosmic-panel || true
    fi
fi

log "Done! Eon OS applets updated successfully."
log "To apply the new Breeze 20px cursor theme and resize cursors across the whole session, log out and log back in."
