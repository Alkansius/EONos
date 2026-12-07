# Eon OS

Modular, consumer-oriented Linux Live ISO built on **Alpine Linux 3.25** (`musl`), **Linux kernel 7.3**, **OpenRC**, **Limine**, **Plymouth**, and **GNOME 51**.

## Repository Structure

- `scripts/build.sh` — Master orchestrator (`--edition=gnome`, `--clean`, `--skip-iso`, `--iso-only`)
- `scripts/lib/common.sh` — Shared chroot, mount, and helper utilities
- `scripts/01-base-core.sh` — Base Alpine 3.25 system, Kernel 7.3, Mesa/Vulkan/VA-API, OpenRC + `elogind`, ZRAM (`zstd`), sysctl tuning, `doas`, Limine + Plymouth, NetworkManager, PipeWire, Flatpak (Flathub), OS branding, Fluent icons, Inter font, `fastfetch`
- `scripts/02-edition-gnome.sh` — Minimal GNOME 51 desktop layer, GNOME Software (Flatpak-only, on-demand), daemon masking, system extensions, custom wallpapers, GDM branding
- `scripts/03-build-iso.sh` — Custom SquashFS + OverlayFS `initramfs` and hybrid BIOS/UEFI ISO packaging via `xorriso` + Limine
- `wallpapers/`, `Logo.png`, `eon-os-logo.png`, `ascii.png` — Custom branding and wallpaper assets

## Building

Host prerequisites (Ubuntu/Debian):

```bash
sudo apt install -y squashfs-tools xorriso
```

Place `alpine-minirootfs-3.25.0-x86_64.tar.gz` in the repository root and run:

```bash
sudo ./scripts/build.sh --edition=gnome
```

Useful flags:
- `--clean` — Re-extract the Alpine minirootfs archive before building
- `--skip-iso` — Build the chroot rootfs without packaging the ISO
- `--iso-only` — Rebuild `initramfs` and `out/eon-os-gnome.iso` from the existing `build/rootfs`

## Testing in QEMU

```bash
# BIOS
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 -vga virtio -display gtk,gl=on \
  -cdrom out/eon-os-gnome.iso -boot d

# UEFI
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 -bios /usr/share/ovmf/OVMF.fd \
  -vga virtio -display gtk,gl=on \
  -cdrom out/eon-os-gnome.iso -boot d
```

Default Live credentials: user `eon` (password `eon`, `doas` enabled) and recovery `root` (password `eon`).
