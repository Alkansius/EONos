# Eon OS

Modular, consumer-oriented Linux Live ISO built on **Alpine Linux 3.25** (`musl`), **Linux kernel 7.3**, **OpenRC**, **Limine**, **Plymouth**, and **COSMIC 1.12**.

## Repository Structure

- `scripts/build.sh` — Master orchestrator (`--edition=cosmic`, `--clean`, `--skip-iso`, `--iso-only`)
- `scripts/lib/common.sh` — Shared chroot, mount, and helper utilities
- `scripts/01-base-core.sh` — Base Alpine 3.25 system, Kernel 7.3, Mesa/Vulkan/VA-API, OpenRC + `elogind`, ZRAM (`zstd`), sysctl tuning, `doas`, Limine + Plymouth, NetworkManager, PipeWire, Flatpak (Flathub), OS branding, Fluent + OneUI4 icons, Inter font, `fastfetch`
- `scripts/02-edition-cosmic.sh` — Minimal COSMIC 1.12 desktop layer (`cosmic-session`, `cosmic-greeter`, `cosmic-store`), `openrc-settingsd`, PipeWire session wrapper, Obsidian+Cyan RON presets, custom wallpapers
- `scripts/03-build-iso.sh` — Custom SquashFS + OverlayFS `initramfs` and hybrid BIOS/UEFI ISO packaging via `xorriso` + Limine
- `config/cosmic/` — Declarative RON configuration presets for COSMIC panel, theme, input, and shortcuts
- `wallpapers/`, `Logo.png`, `Logo.svg`, `eon-os-logo.png`, `ascii.png` — Custom branding and wallpaper assets

## Building

Host prerequisites (Ubuntu/Debian):

```bash
sudo apt install -y squashfs-tools xorriso
```

Place `alpine-minirootfs-3.25.0-x86_64.tar.gz` in the repository root and run:

```bash
sudo ./scripts/build.sh --edition=cosmic --clean
```

Useful flags:
- `--clean` — Re-extract the Alpine minirootfs archive before building
- `--skip-iso` — Build the chroot rootfs without packaging the ISO
- `--iso-only` — Rebuild `initramfs` and `out/eon-os-cosmic.iso` from the existing `build/rootfs`

## Testing in QEMU

```bash
# BIOS
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 -vga virtio -display gtk,gl=on \
  -cdrom out/eon-os-cosmic.iso -boot d

# UEFI
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 -bios /usr/share/ovmf/OVMF.fd \
  -vga virtio -display gtk,gl=on \
  -cdrom out/eon-os-cosmic.iso -boot d
```

Default Live credentials: user `eon` (password `eon`, `doas` enabled) and recovery `root` (password `eon`).
