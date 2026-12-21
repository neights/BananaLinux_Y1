#!/bin/sh
# Buildroot post-image for ROY01C (RK3562): builds eMMC/SD card image with factory uboot.bin + BMPs + uncompressed Image.
set -e
BOARD=${2:-roy01c}
HERE=$(cd "$(dirname "$0")" && pwd)
PREBUILT_KERNEL_DIR="${ROY01C_PREBUILT_KERNEL_DIR:-$HERE/prebuilt/kernel}"
BOOTLOADER_DIR="${ROY01C_BOOTLOADER_DIR:-$HERE/prebuilt/bootloader}"

cd "$BINARIES_DIR"
if [ ! -f "$BINARIES_DIR/Image" ]; then
    if [ -f "$PREBUILT_KERNEL_DIR/Image" ]; then
        cp -f "$PREBUILT_KERNEL_DIR/Image" "$BINARIES_DIR/Image"
    elif [ -f "$PREBUILT_KERNEL_DIR/Image.xz.part00" ]; then
        cat "$PREBUILT_KERNEL_DIR"/Image.xz.part* | xz -dc > "$BINARIES_DIR/Image"
    fi
fi
if [ ! -f "$BINARIES_DIR/rk3562-roy01c.dtb" ] && [ -f "$PREBUILT_KERNEL_DIR/rk3562-roy01c.dtb" ]; then
    cp -f "$PREBUILT_KERNEL_DIR/rk3562-roy01c.dtb" "$BINARIES_DIR/rk3562-roy01c.dtb"
fi
cp -f "$BOOTLOADER_DIR/uboot.bin" "$BINARIES_DIR/uboot.bin"
cp -f "$BOOTLOADER_DIR/rk3562-ro520c-lp3x-v10-linux.dtb" "$BINARIES_DIR/rk3562-ro520c-lp3x-v10-linux.dtb"
cp -f "$BOOTLOADER_DIR"/bmps/*.bmp "$BINARIES_DIR/"
cp -f "$HERE/extlinux.conf.in" "$BINARIES_DIR/extlinux.conf"
cp -f "$HERE/genimage.cfg.in" "$BINARIES_DIR/genimage.cfg"
printf '1\n' > "$BINARIES_DIR/boot-confirm"

rm -rf "$BUILD_DIR/genimage.tmp"
genimage --rootpath "$TARGET_DIR" --tmppath "$BUILD_DIR/genimage.tmp" --inputpath "$BINARIES_DIR" \
    --outputpath "$BINARIES_DIR" --config "$BINARIES_DIR/genimage.cfg"

# Normalize Protective MBR, 1 MiB alignment + 1 MiB trailing gap before Backup GPT, and FirstUsableLBA=34 to match Y1/IceWithOS.
python3 - "$BINARIES_DIR/banana-$BOARD.img" <<'PY'
import os, struct, sys, zlib
S = 512
with open(sys.argv[1], 'r+b') as f:
    old_size = os.fstat(f.fileno()).st_size
    f.seek(S)
    hdr = bytearray(f.read(S))
    assert hdr[:8] == b'EFI PART', 'missing primary GPT header'
    f.seek(2 * S)
    entries = f.read(128 * 128)
    max_end = 0
    for i in range(128):
        s, e = struct.unpack_from('<QQ', entries, i * 128 + 32)
        if s or e:
            max_end = max(max_end, e)
    new_total_bytes = (((max_end + 1) * S + 1048575) // 1048576 + 1) * 1048576
    new_sectors = new_total_bytes // S

    zero_start = (max_end + 1) * S
    if old_size > zero_start:
        f.seek(zero_start)
        rem = old_size - zero_start
        chunk = b'\x00' * 65536
        while rem > 0:
            n = min(rem, len(chunk))
            f.write(chunk[:n])
            rem -= n
    f.truncate(new_total_bytes)

    f.seek(446)
    f.write(struct.pack('<BBBBBBBBII', 0x00, 0x00, 0x02, 0x00, 0xee, 0xff, 0xff, 0xff, 1, min(new_sectors - 1, 0xffffffff)))
    f.seek(510)
    f.write(b'\x55\xaa')

    ecrc = zlib.crc32(entries) & 0xffffffff
    struct.pack_into('<Q', hdr, 24, 1)
    struct.pack_into('<Q', hdr, 32, new_sectors - 1)
    struct.pack_into('<Q', hdr, 40, 34)
    struct.pack_into('<Q', hdr, 48, new_sectors - 34)
    struct.pack_into('<Q', hdr, 72, 2)
    struct.pack_into('<I', hdr, 88, ecrc)
    struct.pack_into('<I', hdr, 16, 0)
    struct.pack_into('<I', hdr, 16, zlib.crc32(hdr[:92]) & 0xffffffff)
    f.seek(S)
    f.write(hdr)

    f.seek((new_sectors - 33) * S)
    f.write(entries)

    bhdr = bytearray(hdr)
    struct.pack_into('<Q', bhdr, 24, new_sectors - 1)
    struct.pack_into('<Q', bhdr, 32, 1)
    struct.pack_into('<Q', bhdr, 40, 34)
    struct.pack_into('<Q', bhdr, 48, new_sectors - 34)
    struct.pack_into('<Q', bhdr, 72, new_sectors - 33)
    struct.pack_into('<I', bhdr, 88, ecrc)
    struct.pack_into('<I', bhdr, 16, 0)
    struct.pack_into('<I', bhdr, 16, zlib.crc32(bhdr[:92]) & 0xffffffff)
    f.seek((new_sectors - 1) * S)
    f.write(bhdr)
PY

gzip -kf9 "banana-$BOARD.img"

VERSION=$(cat "$HERE/../../../VERSION")
U="banana-$BOARD-$VERSION.update"
rm -rf "$U" && mkdir "$U"
cp Image rk3562-roy01c.dtb rootfs.squashfs boot-confirm "$U/"
echo "$VERSION" > "$U/VERSION"
echo "$BOARD" > "$U/board"
(cd "$U" && sha256sum Image rk3562-roy01c.dtb rootfs.squashfs boot-confirm > sha256sums)
tar -cf "$U.tar" "$U"
rm -rf "$U"
echo "ROY01C image: $BINARIES_DIR/banana-$BOARD.img(.gz); update package: $BINARIES_DIR/$U.tar"
