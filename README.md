# BananaOS for AisRock RK3562 (`ROY01C / Y1`)

> [!NOTE]
> **Adapted Community Fork (`v0.8.1`)**: This repository is an unofficial adapted fork of upstream [Bananalinux/BananaLinux](https://github.com/Bananalinux/BananaLinux) (based on `4323ca9d` with `v0.8.1` improvements), ported from the dual-screen Anbernic RG DS / RG DS Plus to the single-screen **AisRock RK3562 (`ROY01C / Y1`)** handheld.
>
> All original BananaOS UI, BananaFront, BananaDS, Store, and system architecture credits belong to the upstream [BananaOS](https://github.com/Bananalinux/BananaLinux) authors and contributors.

---

## Hardware Target (`roy01c`)

| Component | Specification |
|---|---|
| **SoC** | Rockchip RK3562 (`4× Cortex-A53`) |
| **GPU** | ARM Mali-G52 via upstream `Panfrost` (`Linux 6.6.89-banana-roy01c`) |
| **Memory** | 2 GiB LPDDR3 |
| **Display** | Single portrait MIPI-DSI panel (`1080×1620@60Hz` `DSI-1`), rotated `270°` (`90° CCW`) to `1620×1080` landscape |
| **Touch** | Synaptics DSX (`synaptics_dsx_i2c`, coordinate-transformed to match landscape rotation) |
| **PMIC & Audio** | RK817 PMIC / Codec (`DAC Playback Volume`, `Playback Path`, `hp2extamplifier` on `GPIO3_C3`) |
| **Wireless** | AIC8800DL Wi-Fi / Bluetooth (`hci_uart` + `rfkill`) |
| **Controls** | `play_joystick` + `KEY_FN` (M key) / `FN1` / `FN2` |

---

## Key Adaptations for Single-Panel RK3562 (`ROY01C / Y1`)

### 1. Board & Buildroot Support
- Buildroot defconfig, post-build/post-image hooks, and external rules:
  - [`buildroot/configs/banana_roy01c_defconfig`](buildroot/configs/banana_roy01c_defconfig)
  - [`buildroot/board/roy01c/`](buildroot/board/roy01c/)
  - [`buildroot/external.mk`](buildroot/external.mk)
- **A/B OTA & Root SSH**: OTA packaging targets `roy01c-*` in [`system/rootfs/usr/libexec/banana/update`](system/rootfs/usr/libexec/banana/update); root SSH login enabled (`ruishuoroy01c`) for development and debugging.

### 2. Single-Panel UI & System Daemon (`banana-ui` / `bananad`)
- **Rotated Single-Panel UI** (`ui/src/kms.cpp`, `ui/src/input.cpp`, `ui/src/main.cpp`): Renders BananaOS on `DSI-1` at `1440×1080` (`270°` rotated) with virtual top/bottom screen toggling via **`FN1` / `R3` / `F2`**.
- **RK817 Audio & Volume Curve**:
  - `system/bananad/bananad.c` binds ROY01C mixer control to `DAC` instead of `Master`.
  - `system/rootfs/usr/libexec/banana/volume` applies a 101-step perceptual `RK817_DAC_TABLE` (`0..252`) to `DAC Playback Volume` (avoiding `rk817_dac_vol_put` `-EINVAL` above `252`).
- **Backlight, Display & Bluetooth Hardware Paths**:
  - `bananad.c` and `ui/src/settings.cpp` resolve `/sys/class/backlight/backlight` on `roy01c`.
  - `system/rootfs/usr/libexec/banana/panel-tune` skips panel timing mutations on `roy01c` to protect `/boot/*/rk3562-roy01c.dtb`.
  - `system/rootfs/usr/libexec/banana/bluetooth` unblocks/blocks via `rfkill` on `roy01c` without unloading built-in drivers.

### 3. Emulators, Store & Companion Apps
- **RetroArch**: `play_joystick` autoconfig ([`buildroot/package/retroarch/play_joystick.cfg`](buildroot/package/retroarch/play_joystick.cfg)) and RGUI/OSD menu rotation ([`buildroot/patches/retroarch/0007-gfx-gl2-rotate-rgui-menu-and-osd-with-video_rotation.patch`](buildroot/patches/retroarch/0007-gfx-gl2-rotate-rgui-menu-and-osd-with-video_rotation.patch)).
- **BananaDS (`bananads`)**: Single-panel side-by-side / swap modes with `270°` rotated blit & touch ([`buildroot/patches/bananads/0014-kms-single-panel-rotation-and-roy01c-keys.patch`](buildroot/patches/bananads/0014-kms-single-panel-rotation-and-roy01c-keys.patch)), **`FN1`** screen swap, **`FN2`** layout switch, and automatic fallback in `run-nds`.
- **PPSSPP (`PPSSPPSDL`)**: Native GL/SDL `270°` rotation ([`buildroot/package/ppsspp/0005-gl-sdl-display-rotation.patch`](buildroot/package/ppsspp/0005-gl-sdl-display-rotation.patch)), enabled via `BANANA_ROTATE=270` in `run-psp`.
- **SDL2 KMSDRM Opt-in Rotation (`SDL_KMSDRM_ROTATE=270`)**: [`buildroot/patches/sdl2/0005-kmsdrm-display-rotation.patch`](buildroot/patches/sdl2/0005-kmsdrm-display-rotation.patch) + `LD_PRELOAD=/usr/lib/banana/libbanana-glrot.so` (`ui/src/glrot.c`), covering `SDL_RenderPresent`, `SDL_GL_SwapWindow`, GLES2 FBO proxy, and evdev touch in `run-port`.
- **Single-Panel Companion Apps & Store**:
  - `run-store` & `run-dodakvarter`: Launch via SDL2 KMSDRM (`SDL_KMSDRM_ROTATE=270`, `DK_SDL_LAYOUT=side`, `DK_WINDOW_SIZE=800x600`, `play_joystick` mapping).
  - `banana-activity`: Single-panel `270°` rotated (`1440×1080` centered) with **`R3`** (`BTN_THUMBR`) screen toggle and bottom-screen touch mapping.
  - `banana-randomizer`: Single-panel `270°` rotated side-by-side (`800×600` × 2) with rotated bottom-panel touch.
  - `run-gw`, `run-pokedaisy`, `run-bank`: Switched to KMSDRM + `SDL_KMSDRM_ROTATE=270` (with `POCKET_SECOND_SCREEN=right` for `run-pokedaisy`).

---

## Prebuilt Kernel, Bootloader & Kernel Source Placement

Raw kernel source trees are excluded from Git so you can clone and build bootable images out of the box using the included prebuilt binaries:

- **Prebuilt Kernel (`6.6.89-banana-roy01c`), DTB & Modules** in [`buildroot/board/roy01c/prebuilt/kernel/`](buildroot/board/roy01c/prebuilt/kernel/README.md):
  - `Image.xz.part00`, `Image.xz.part01`, `Image.xz.part02` — split `xz`-compressed uncompressed AArch64 `Image` (automatically reassembled and decompressed during image build by [`buildroot/board/roy01c/post-image.sh`](buildroot/board/roy01c/post-image.sh))
  - `rk3562-roy01c.dtb` — ROY01C board device tree
  - `modules.tar.gz` — matching kernel modules unpacked into target rootfs by [`buildroot/board/roy01c/post-build.sh`](buildroot/board/roy01c/post-build.sh)
  - `SHA256SUMS` — checksums for all prebuilt kernel files
- **Prebuilt U-Boot & Boot Assets** in `buildroot/board/roy01c/prebuilt/bootloader/`:
  - `uboot.bin`, `rk3562-ro520c-lp3x-v10-linux.dtb`, and `bmps/*.bmp`

If you want to **rebuild Linux `6.6.89` from source**, place the external BSP/driver directories alongside this repository:

```text
<workspace>/
├── banana-os/                                      # this repository
├── kernel-rockchip-5.10/                           # zed_joystick, synaptics_dsx, aic8800 & firmware
└── y1image/
    ├── rockchip-kernel-6.6-1ba51b059f25.tar.gz     # Rockchip Linux 6.6 BSP tarball
    └── board/roy01c/6.6/                           # roy01c.config, rk3562-roy01c.dts, board patches
```

See **[`buildroot/board/roy01c/prebuilt/kernel/README.md`](buildroot/board/roy01c/prebuilt/kernel/README.md)** and **[`README_ROY01C.md`](README_ROY01C.md)** for full kernel replacement and source build instructions.

---

## Building & Updating

### Build Full Image & OTA Package
```sh
make roy01c
```

Outputs under `output/roy01c/images/`:
- `banana-roy01c.img.gz` — compressed SD/eMMC flashable image
- `banana-roy01c-0.8.1.update.tar` — A/B OTA update package

### Install OTA Update (No Reflash Required)
Copy `banana-roy01c-0.8.1.update.tar` to `/data/updates/` on the device and install from **Settings › System › Update**, or run over SSH:
```sh
/usr/libexec/banana/update apply /data/updates/banana-roy01c-0.8.1.update.tar && reboot
```

---

## Upstream & License

- **Upstream Repository**: [Bananalinux/BananaLinux](https://github.com/Bananalinux/BananaLinux)
- **License**: See [`LICENSE`](LICENSE) and [`THIRD_PARTY.md`](THIRD_PARTY.md).
