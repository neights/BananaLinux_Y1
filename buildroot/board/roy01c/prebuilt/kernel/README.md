# RK3562 (ROY01C / Y1) Prebuilt Kernel & Source Placement Guide

This directory contains the pre-compiled **Linux `6.6.89-banana-roy01c`** kernel binaries for the AisRock RK3562 (`roy01c`) single-panel handheld, so `make roy01c` builds bootable images directly without bundling the full kernel source tree in Git.

## 1. Prebuilt Files in This Repository

### Kernel (`buildroot/board/roy01c/prebuilt/kernel/`)

- `Image.xz.part00..02`: Split `xz`-compressed archive of the uncompressed AArch64 Linux kernel `Image` (`6.6.89-banana-roy01c`, SHA-256 `3ce92692bba86268bc6330f9ca4a28e0af35def966b5b5b10ba64ab2439b9090`), with Panfrost GPU support, initramfs disabled, `CONFIG_SQUASHFS_ZSTD/LZ4/LZO` enabled, and AIC8800 Wi-Fi/BT firmware built in. Automatically reassembled & decompressed to `Image` during `make roy01c` by `buildroot/board/roy01c/post-image.sh` (or manually via `cat Image.xz.part* | xz -dc > Image`).
- `rk3562-roy01c.dtb`: Compiled device tree for the ROY01C board (`DSI-1` `1080×1620@60Hz`, RK817 PMIC/codec, Synaptics DSX touch, `play_joystick`, Panfrost OPP).
- `modules.tar.gz`: Kernel modules archive (`lib/modules/6.6.89-banana-roy01c/...`, unpacked automatically into `$(TARGET_DIR)` by `buildroot/board/roy01c/post-build.sh`).
- `SHA256SUMS`: SHA-256 checksums for `Image.xz.part00..02`, `rk3562-roy01c.dtb`, and `modules.tar.gz`.

### Bootloader (`buildroot/board/roy01c/prebuilt/bootloader/`)

- `uboot.bin`: Factory Rockchip U-Boot (`2017.09`) + ATF/OP-TEE loader image.
- `rk3562-ro520c-lp3x-v10-linux.dtb`: Early DTB loaded by factory U-Boot from `/device_trees/` on the `BANANA-BOOT` FAT32 partition.
- `bmps/*.bmp`: 8 boot/charging BMP images (`logo.bmp`, `logo_kernel.bmp`, `usb.bmp`, `battery_*.bmp`) expected in the root of `BANANA-BOOT`.

---

## 2. How to Replace Only the Prebuilt Kernel

If you build `Image`, `rk3562-roy01c.dtb`, and `lib/modules/6.6.89-banana-roy01c` externally:

1. Copy the new `Image` and `rk3562-roy01c.dtb` into `buildroot/board/roy01c/prebuilt/kernel/` (or replace `Image.xz.part*` via `xz -c Image | split -b 3700000 -d -a 2 - buildroot/board/roy01c/prebuilt/kernel/Image.xz.part` and remove `Image`; `post-image.sh` supports raw `Image` first and falls back to `Image.xz.part*`).
2. Pack the matching `/lib/modules/<kver>` directory preserving the `lib/modules/...` relative prefix:
   ```sh
   tar -czf buildroot/board/roy01c/prebuilt/kernel/modules.tar.gz \
       -C <staging_or_modules_root> lib/modules/6.6.89-banana-roy01c
   ```
3. Regenerate `SHA256SUMS`:
   ```sh
   (cd buildroot/board/roy01c/prebuilt/kernel && sha256sum Image.xz.part* rk3562-roy01c.dtb modules.tar.gz > SHA256SUMS)
   ```
4. Re-run `make roy01c` (or run `post-build.sh`, `mksquashfs`, and `post-image.sh` directly).

---

## 3. Where to Place Kernel Source to Rebuild Linux 6.6 from Source

The Git repository intentionally excludes raw kernel source trees. To rebuild Linux 6.6 from source with Buildroot:

1. Place the external kernel & BSP directories **alongside** the `banana-os` repository (one level above `banana-os/`, i.e. sibling directories under the workspace root):
   ```text
   <workspace>/
   ├── banana-os/                          # this repository
   ├── kernel-rockchip-5.10/               # legacy 5.10 drivers & AIC8800 firmware:
   │   ├── drivers/input/joystick/zed_joystick.c
   │   ├── drivers/input/touchscreen/synaptics_dsx/
   │   ├── drivers/net/wireless/aic8800/
   │   └── firmware/*8800d80*
   └── y1image/
       ├── rockchip-kernel-6.6-1ba51b059f25.tar.gz   # Rockchip Linux 6.6 BSP tarball
       └── board/roy01c/6.6/
           ├── roy01c.config               # base kernel config fragment
           ├── rk3562-roy01c.dts           # board DTS
           ├── input.patch
           ├── rk817.patch
           ├── rk628-pm.patch
           └── wireless.patch
   ```
   If your directories are elsewhere, override `BANANA_RK3562_510` and `BANANA_RK3562_Y1_BOARD` when invoking `make` (see `buildroot/external.mk`), or edit the commented path in `buildroot/configs/banana_roy01c_defconfig`.

2. In-repo BananaOS Panfrost/RK3562 patches & config fragment (already included in Git):
   - `buildroot/board/roy01c/linux-patches/0001-drm-panfrost-rk3562-irq-and-clocks.patch`
   - `buildroot/board/roy01c/linux-patches/0002-drm-panfrost-rk3562-opp-supported-hw.patch`
   - `buildroot/board/roy01c/linux-roy01c-banana.fragment`

3. Enable `BR2_LINUX_KERNEL=y` and uncomment the `BR2_LINUX_KERNEL_*` lines in `buildroot/configs/banana_roy01c_defconfig`, then run:
   ```sh
   make roy01c
   ```
