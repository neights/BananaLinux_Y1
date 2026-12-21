# BananaOS for AisRock RK3562 (`ROY01C / Y1`)

This fork adapts BananaOS (`0.8.1`) to the **AisRock RK3562 (`roy01c`)** single-panel handheld (`4× Cortex-A53`, Mali-G52 Panfrost, 2 GiB LPDDR3, `1080×1620@60Hz` portrait DSI-1 panel rotated 270° / 90° CCW to `1620×1080` landscape).

## Key Adaptations

- **Board & Buildroot config**: [banana_roy01c_defconfig](buildroot/configs/banana_roy01c_defconfig), [buildroot/board/roy01c/](buildroot/board/roy01c/), [buildroot/external.mk](buildroot/external.mk)
- **Single-panel UI & hardware daemon**:
  - `banana-ui` (`ui/src/kms.cpp`, `ui/src/input.cpp`, `ui/src/main.cpp`): `1440×1080` rotated single-panel layout with virtual top/bottom screen toggle (`FN1` / `R3` / `F2`).
  - `bananad` & system helpers (`system/bananad/bananad.c`, `system/rootfs/usr/libexec/banana/`): RK817 `DAC` mixer + 101-step `0..252` `volume` curve, `KEY_FN` (M button) support, `/sys/class/backlight/backlight` auto-detection, `rfkill`-based `bluetooth` toggle, and `panel-tune` skip on `roy01c`.
- **Emulators, Store & Companion Apps**:
  - **RetroArch**: `play_joystick` autoconfig (`buildroot/package/retroarch/play_joystick.cfg`), RGUI/OSD rotation (`buildroot/patches/retroarch/0007-gfx-gl2-rotate-rgui-menu-and-osd-with-video_rotation.patch`).
  - **BananaDS** (`bananads`): Single-panel side-by-side / swap layout + `270°` rotated blit & touch (`buildroot/patches/bananads/0014-kms-single-panel-rotation-and-roy01c-keys.patch`), `FN1` swap / `FN2` layout toggle, automatic fallback in `run-nds`.
  - **PPSSPP** (`PPSSPPSDL`): Native GL/SDL `270°` rotation (`buildroot/package/ppsspp/0005-gl-sdl-display-rotation.patch`), enabled via `BANANA_ROTATE=270` in `run-psp`.
  - **SDL2 KMSDRM Ports** (`run-port`): Opt-in `SDL_KMSDRM_ROTATE=270` rotation in SDL2 (`buildroot/patches/sdl2/0005-kmsdrm-display-rotation.patch`) covering GLES2, `SDL_RenderPresent`, `SDL_GL_SwapWindow`, and evdev touch + `LD_PRELOAD=/usr/lib/banana/libbanana-glrot.so` (`ui/src/glrot.c`).
  - **Store & Apps**: `run-store` / `run-dodakvarter` (SDL2 rotated side-by-side), `banana-activity` (single-panel `270°` + `R3` swap), `banana-randomizer` (rotated side-by-side), and `run-gw` / `run-pokedaisy` / `run-bank` (KMSDRM `270°` rotation).

## Prebuilt Kernel & Kernel Source Placement

Raw kernel source trees are excluded from Git. Pre-compiled kernel (`6.6.89-banana-roy01c`) and factory bootloader binaries are bundled under:

- **Prebuilt Kernel, DTB & Modules**: [`buildroot/board/roy01c/prebuilt/kernel/`](buildroot/board/roy01c/prebuilt/kernel/README.md) (`Image.xz.part00..02` auto-reassembled by `post-image.sh`, `rk3562-roy01c.dtb`, `modules.tar.gz`)
- **Prebuilt U-Boot & BMPs**: `buildroot/board/roy01c/prebuilt/bootloader/` (`uboot.bin`, `rk3562-ro520c-lp3x-v10-linux.dtb`, `bmps/*.bmp`)

See **[buildroot/board/roy01c/prebuilt/kernel/README.md](buildroot/board/roy01c/prebuilt/kernel/README.md)** for full instructions on replacing the prebuilt kernel or placing the Linux 6.6 source tree alongside `banana-os/` to rebuild from source.

## Building

```sh
make roy01c
```

Outputs under `output/roy01c/images/`:
- `banana-roy01c.img.gz` (compressed SD/eMMC flashable image)
- `banana-roy01c-0.8.1.update.tar` (OTA update package)
