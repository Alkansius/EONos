# EON OS 3.0 "Cyan"

Modular, lightweight Linux operating system built on **Alpine Linux 3.25** (`musl`), **Linux kernel 7.3**, **OpenRC**, **Limine**, **Plymouth**, and custom **EON Shell** (Rust + GTK4 + EON Frame Wayland compositor), with optional legacy **Eon COSMIC** edition, **EON Connect** (Sailfish OS bridge), **EON Music**, and **UEFI Secure Boot** (`sbctl` + UKI).

- **Website:** <https://alkansius.github.io/EONos/>
- **System Requirements:** 2GB RAM minimum (4+ GB recommended), x86_64 CPU (Intel/AMD GPU VA-API + Vulkan supported)

## Screenshots

| Control Center (`eon-applet-hub`) | App Drawer (`eon-applet-drawer`) |
| :---: | :---: |
| ![Eon OS Control Center](docs/assets/showcase/screen-control-center.jpg) | ![Eon OS App Drawer](docs/assets/showcase/screen-drawer.jpg) |

| `fastfetch` + `htop` (908 MB RAM) | Multitasking Workflow |
| :---: | :---: |
| ![Eon OS System Monitor](docs/assets/showcase/screen-fastfetch-htop.png) | ![Eon OS Multitasking](docs/assets/showcase/screen-multitask.jpg) |

## Repository Structure

- `scripts/build.sh` — Master orchestrator (`--edition=eon-de|cosmic`, `--clean`, `--skip-iso`, `--iso-only`)
- `scripts/lib/common.sh` — Shared chroot, mount, and helper utilities
- `scripts/01-base-core.sh` — Base Alpine 3.25 system, Kernel 7.3, Mesa/Vulkan/VA-API, OpenRC + `elogind`, `upower` + `power-profiles-daemon`, `udisks2` + `gvfs`, ZRAM (`zstd`), sysctl tuning, `doas`, Limine + Plymouth, Secure Boot tools (`sbctl`, `efi-mkuki`, `systemd-efistub`, `sbsigntool`, `kernel-hooks`), NetworkManager, PipeWire, Flatpak (Flathub), OS branding, Fluent + OneUI4 icons, Inter font, `fastfetch`
- `scripts/02-edition-eon-de.sh` — **EON OS 3.0 "Cyan"** desktop layer (**EON Shell** + **EON Frame** + `eon-settings` + `eon-phone` + `eon-connect` + `eon-music`)
- `scripts/02-edition-cosmic.sh` — Optional **Eon COSMIC** desktop layer (`cosmic-session`, `cosmic-greeter`, `cosmic-store`, unbranded COSMIC apps)
- `scripts/eon-secureboot` & `scripts/90-eon-secureboot.hook` — Custom-key UEFI Secure Boot manager (UKI + Limine `enroll-config` + direct UEFI NVRAM entry) and Alpine `kernel-hooks` auto re-sign trigger
- `scripts/03-build-iso.sh` — Custom SquashFS + OverlayFS `initramfs` and hybrid BIOS/UEFI ISO packaging via `xorriso` + Limine (`out/EON OS 3.0 Cyan.iso`)
- `applets/` — Custom Rust/libcosmic panel widgets (`eon-applet-hub` 3-zone telemetry ring & Control Center, `eon-applet-drawer` 4-column launcher)
- `config/cosmic/` — Declarative RON configuration presets for Eon COSMIC panel, theme, input, window hints/buttons, and shortcuts
- `installer/` — Native GTK4 + Libadwaita disk installer (`eon-installer` & `eon-install-backend`)
- `docs/` — GitHub Pages landing site (`https://alkansius.github.io/EONos/`)
- `wallpapers/`, `assets/` — Custom branding, wallpaper, and launcher icon assets

## Building

Host prerequisites (Ubuntu/Debian):

```bash
sudo apt install -y squashfs-tools xorriso
```

Place `alpine-minirootfs-3.25.0-x86_64.tar.gz` in the repository root and run:

```bash
# EON OS 3.0 "Cyan" (EON Shell) -> out/EON OS 3.0 Cyan.iso
sudo ./scripts/build.sh --edition=eon-de --clean
```

Useful flags:
- `--clean` — Re-extract the Alpine minirootfs archive before building
- `--skip-iso` — Build the chroot rootfs without packaging the ISO
- `--iso-only` — Rebuild `initramfs` and the ISO from the existing `build/rootfs`

## Testing in QEMU

```bash
# BIOS
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 -vga virtio -display gtk,gl=on \
  -cdrom "out/EON OS 3.0 Cyan.iso" -boot d

# UEFI
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 -bios /usr/share/ovmf/OVMF.fd \
  -vga virtio -display gtk,gl=on \
  -cdrom "out/EON OS 3.0 Cyan.iso" -boot d
```

Default Live credentials: user `eon` (password `eon`, `doas` enabled) and recovery `root` (password `eon`).

## Multi-Tier Security Architecture

EON OS 3.0 "Cyan" uses a layered trust model where each tier closes a distinct attack vector — from downloading the ISO to everyday app usage:

1. **Tier 1 — Supply-Chain Verification (GPG Release Signatures):**
   Every ISO release ships with `SHA256SUMS`, `SHA256SUMS.asc`, and the public key `eon-os-release.asc` (`44112BC76C978871`). Verifying the GPG signature before flashing ensures the image is authentic and prevents forged or compromised forks.
2. **Tier 2 — Machine-Local UEFI Secure Boot (`sbctl` + UKI + Limine):**
   Instead of sharing a single distributor signing key or third-party Microsoft shim (where one leaked key affects every user), EON OS generates a **unique cryptographic keypair locally on each user's PC**. `eon-secureboot` bundles and signs local Unified Kernel Images (`efi-mkuki` + `systemd-efistub` with `linux-lts`, machine-specific `initramfs`, and root cmdline), enrolls the `limine.conf` BLAKE2b checksum into `BOOTX64.EFI`, registers a direct UEFI NVRAM entry (`Eon OS (Secure Boot)`), and automatically re-signs on every kernel update via `/etc/kernel-hooks.d/90-eon-secureboot.hook` and `eon-update`.
   - **Enabling Secure Boot on Any PC:**
     1. Temporarily disable Secure Boot in BIOS to boot the Live USB and install EON OS (independent Live ISOs are not Microsoft-signed).
     2. Enter UEFI/BIOS setup, disable vendor key-lock protection if present (e.g. HP Sure Start Secure Boot Keys Protection), and clear Secure Boot keys to enter **Setup Mode**.
     3. Boot EON OS and open **Settings → System → Secure Boot → Enable Secure Boot** (or run `eon-secureboot enable`) to generate unique local keys, sign UKI + Limine, and enroll keys into UEFI NVRAM.
     4. Reboot into UEFI/BIOS and turn **Secure Boot ON**.
3. **Tier 3 — Firmware Perimeter (BIOS Administrator Password):**
   After activating Secure Boot, set a BIOS Administrator Password in UEFI setup to prevent physical tampering, clearing keys, or booting unauthorized USB media.
4. **Tier 4 — Application Isolation (Flatpak Sandbox):**
   Everyday desktop applications run inside Bubblewrap containers with XDG Portals, keeping the minimal Alpine Linux (`musl`) base untouched.

## Verifying ISO Integrity and Signature

Each **Eon OS** release includes `SHA256SUMS`, `SHA256SUMS.asc` (GPG signature), and the public key `eon-os-release.asc`.

- **Key ID:** `44112BC76C978871`
- **Fingerprint:** `414C1CED1AFD8F22A46A5F4844112BC76C978871`
- **UID:** `EON OS Release <alkansius@gmail.com>`

1. Download the `*.iso`, `SHA256SUMS`, `SHA256SUMS.asc`, and `eon-os-release.asc` files from the release page into the same folder.
2. Import the public key and verify the fingerprint:
   ```bash
   gpg --import eon-os-release.asc
   gpg --fingerprint 44112BC76C978871
   ```
   Confirm the printed fingerprint matches `414C 1CED 1AFD 8F22 A46A  5F48 4411 2BC7 6C97 8871`.
3. Verify the detached signature on `SHA256SUMS`:
   ```bash
   gpg --verify SHA256SUMS.asc SHA256SUMS
   ```
   Confirm GPG reports a `Good signature` from `EON OS Release <alkansius@gmail.com>`.
4. Verify the ISO checksum:
   ```bash
   sha256sum -c SHA256SUMS --ignore-missing
   ```
   Confirm the downloaded `.iso` file reports `OK`.

