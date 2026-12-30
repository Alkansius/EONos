#!/bin/sh
# End-to-end Alpine 3.25 test for eon-secureboot (real linux-lts, efi-mkuki, limine enroll-config, sbctl, sbverify).

set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SB="${SCRIPT_DIR}/eon-secureboot"

TMP="$(mktemp -d /tmp/eon-sb-test.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT INT TERM

BOOT_DIR="${TMP}/boot"
STATE_DIR="${TMP}/state"
EFI_DIR="${TMP}/efi"
EFIVARS="${EFI_DIR}/efivars"
INSTALLED_FILE="${TMP}/eon-installed"
SB_GUID="8be4df61-93ca-11d2-aa0d-00e098032b8c"

mkdir -p "${BOOT_DIR}/limine" "${EFIVARS}" "${TMP}/os"

write_efivar() {
    name="$1"
    val="$2"
    python3 -c '
import sys
path, val = sys.argv[1], int(sys.argv[2])
with open(path, "wb") as f:
    f.write(b"\x06\x00\x00\x00" + bytes([val]))
' "${EFIVARS}/${name}-${SB_GUID}" "$val"
}

assert_eq() {
    label="$1"
    expected="$2"
    actual="$3"
    if [ "$expected" != "$actual" ]; then
        printf 'FAIL [%s]: expected=%s actual=%s\n' "$label" "$expected" "$actual" >&2
        exit 1
    fi
    printf 'PASS [%s]: %s\n' "$label" "$actual"
}

get_kv() {
    out="$1"
    key="$2"
    printf '%s\n' "$out" | awk -F= -v k="$key" '$1==k { sub(/^[^=]*=/, ""); print; exit }'
}

export EON_SB_BOOT_DIR="$BOOT_DIR"
export EON_SB_STATE_DIR="$STATE_DIR"
export EON_SB_EFI_DIR="$EFI_DIR"
export EON_SB_INSTALLED_FILE="$INSTALLED_FILE"
export EON_SB_ROOT_UUID="11111111-2222-3333-4444-555555555555"
export EON_SB_OS_RELEASE="${TMP}/os-release"
export EON_SB_VMLINUZ="${BOOT_DIR}/vmlinuz-lts"
export EON_SB_INITRAMFS="${BOOT_DIR}/initramfs-lts"
export EON_SB_LIMINE_EFI_SRC="/usr/share/limine/BOOTX64.EFI"
export EON_SB_DRY_ENROLL=1

cat > "$EON_SB_OS_RELEASE" <<'EOF'
NAME="EON OS"
PRETTY_NAME="EON OS 3.0 (Cyan)"
ID=eon
VERSION="3.0 (Cyan)"
VERSION_ID=3.0
VERSION_CODENAME=cyan
EOF

ORIG_CONF="${TMP}/orig-limine.conf"
cat > "$ORIG_CONF" <<'EOF'
timeout: 0
quiet: yes

/Eon OS
    protocol: linux
    path: boot():/vmlinuz-lts
    module_path: boot():/initramfs-lts
    cmdline: root=UUID=11111111-2222-3333-4444-555555555555 rootfstype=ext4 rw quiet splash

/Eon OS (Verbose Recovery)
    protocol: linux
    path: boot():/vmlinuz-lts
    module_path: boot():/initramfs-lts
    cmdline: root=UUID=11111111-2222-3333-4444-555555555555 rootfstype=ext4 rw eon.verbose loglevel=4
EOF
cp "$ORIG_CONF" "${BOOT_DIR}/limine/limine.conf"

# Pick real installed kernel image.
cp /boot/vmlinuz-lts "$EON_SB_VMLINUZ"
printf 'fake-initramfs-payload' | gzip -c > "$EON_SB_INITRAMFS"
KVER="$(ls -1t /lib/modules | head -n 1)"

# 1. Verify all 6 status states.
rmdir "$EFI_DIR" 2>/dev/null || rm -rf "$EFI_DIR"
out="$(sh "$SB" status --kv)"
assert_eq "status_bios_only" "bios_only" "$(get_kv "$out" STATE)"

mkdir -p "$EFIVARS"
write_efivar SecureBoot 0
write_efivar SetupMode 0
rm -f "$INSTALLED_FILE"
out="$(sh "$SB" status --kv)"
assert_eq "status_live_session" "live_session" "$(get_kv "$out" STATE)"

touch "$INSTALLED_FILE"
out="$(sh "$SB" status --kv)"
assert_eq "status_need_setup_mode" "need_setup_mode" "$(get_kv "$out" STATE)"

write_efivar SetupMode 1
out="$(sh "$SB" status --kv)"
assert_eq "status_setup_mode" "setup_mode" "$(get_kv "$out" STATE)"
assert_eq "can_reboot_uefi_absent" "0" "$(get_kv "$out" CAN_REBOOT_UEFI)"

python3 -c '
import sys
with open(sys.argv[1], "wb") as f:
    f.write(b"\x06\x00\x00\x00\x01\x00\x00\x00\x00\x00\x00\x00")
' "${EFIVARS}/OsIndicationsSupported-${SB_GUID}"
out="$(sh "$SB" status --kv)"
assert_eq "can_reboot_uefi_present" "1" "$(get_kv "$out" CAN_REBOOT_UEFI)"

sh "$SB" reboot-uefi
python3 -c '
import sys
data = open(sys.argv[1], "rb").read()
assert data == b"\x07\x00\x00\x00\x01\x00\x00\x00\x00\x00\x00\x00", f"unexpected bytes: {data!r}"
print("PASS [reboot_uefi_payload]: 12 bytes OK")
' "${EFIVARS}/OsIndications-${SB_GUID}"

# 2. Enable (dry enroll) with real efi-mkuki + limine enroll-config + sbctl + sbverify.
sh "$SB" enable --kver "$KVER"
[ -f "${STATE_DIR}/limine.conf.linux-backup" ] || { echo "FAIL: backup limine.conf missing" >&2; exit 1; }
grep -q 'protocol: efi' "${BOOT_DIR}/limine/limine.conf" || { echo "FAIL: protocol: efi missing" >&2; exit 1; }
grep -q 'boot():/EFI/eon/eon-os.efi' "${BOOT_DIR}/limine/limine.conf" || { echo "FAIL: normal UKI path missing" >&2; exit 1; }
grep -q 'boot():/EFI/eon/eon-os-recovery.efi' "${BOOT_DIR}/limine/limine.conf" || { echo "FAIL: recovery UKI path missing" >&2; exit 1; }

sh "$SB" verify

state_mode="$(stat -c '%a' "${STATE_DIR}/state")"
assert_eq "state_mode" "644" "$state_mode"

write_efivar SetupMode 0
write_efivar SecureBoot 0
out="$(sh "$SB" status --kv)"
assert_eq "status_ready_to_reboot" "ready_to_reboot" "$(get_kv "$out" STATE)"

write_efivar SecureBoot 1
out="$(sh "$SB" status --kv)"
assert_eq "status_active" "active" "$(get_kv "$out" STATE)"

# 3. Sync after initramfs change.
printf 'updated-initramfs-payload' | gzip -c > "$EON_SB_INITRAMFS"
sh "$SB" sync --if-enabled --kver "$KVER"
sh "$SB" verify

# 4. Disable restores original limine.conf byte-for-byte and removes UKIs.
sh "$SB" disable
cmp -s "$ORIG_CONF" "${BOOT_DIR}/limine/limine.conf" || { echo "FAIL: limine.conf not restored byte-for-byte" >&2; exit 1; }
[ ! -e "${BOOT_DIR}/EFI/eon/eon-os.efi" ] || { echo "FAIL: eon-os.efi still exists" >&2; exit 1; }
[ ! -e "${BOOT_DIR}/EFI/eon/eon-os-recovery.efi" ] || { echo "FAIL: eon-os-recovery.efi still exists" >&2; exit 1; }
grep -q '^EON_SB_ENABLED=0$' "${STATE_DIR}/state" || { echo "FAIL: EON_SB_ENABLED not reset to 0" >&2; exit 1; }

# sync --if-enabled must be a no-op once disabled.
touch "${TMP}/before"
sleep 1
sh "$SB" sync --if-enabled --kver "$KVER"
[ ! -e "${BOOT_DIR}/EFI/eon/eon-os.efi" ] || { echo "FAIL: sync --if-enabled recreated UKI while disabled" >&2; exit 1; }

echo "ALL_SECUREBOOT_TESTS_PASSED"
