#!/bin/sh
# Buildroot post-build for ROY01C (RK3562): wraps board/rgds/post-build.sh and installs single-panel & GPU settings.
set -e
T=$1
HERE=$(cd "$(dirname "$0")" && pwd)

chmod 0755 "$T/usr/libexec/banana/board" "$T/usr/libexec/banana/run-"* "$T/usr/libexec/banana/firstboot" 2>/dev/null || true

if [ ! -d "$T/lib/modules/6.6.89-banana-roy01c" ] && [ -f "$HERE/prebuilt/kernel/modules.tar.gz" ]; then
    mkdir -p "$T/lib/modules"
    tar -xzf "$HERE/prebuilt/kernel/modules.tar.gz" -C "$T"
fi

sh "$HERE/../rgds/post-build.sh" "$T" "${2:-roy01c}"

mkdir -p "$T/etc/modprobe.d" "$T/etc/banana"
printf 'blacklist bifrost_kbase\n' > "$T/etc/modprobe.d/banana-gpu.conf"
cat <<'EOF' > "$T/etc/banana/env"
export BANANA_TOP=DSI-1
export BANANA_ROTATE=270
export BANANA_SWAP_KEY=615
EOF

if [ -f "$T/etc/inittab" ]; then
    sed -i 's/ttyS2/ttyFIQ0/g' "$T/etc/inittab"
fi

if [ -f "$T/etc/banana/settings.conf" ]; then
    sed -i \
        -e 's/^ra_audio_latency = .*/ra_audio_latency = 128/' \
        -e 's/^ra_frontend = .*/ra_frontend = retroarch/' \
        -e 's/^retroarch_panel = .*/retroarch_panel = off/' \
        -e 's/^nds_emulator = .*/nds_emulator = bananads/' \
        -e 's/^ssh = .*/ssh = on/' \
        "$T/etc/banana/settings.conf"
fi

if [ -f "$T/etc/shadow" ]; then
    sed -i 's|^root:[^:]*:|root:$6$roy01c2026$t.wCA4eMlPJ5jBU3oDDrzGO6RfkEx5dRXifH.2seZdYWUCfN2ohsxxoKVeInBlMNDZWIi7bHIziKiw/FYeXgn0:|' "$T/etc/shadow"
fi

ra_set() {
    if grep -q "^$1 = " "$T/etc/banana/retroarch.cfg"; then
        sed -i "s|^$1 = .*|$1 = \"$2\"|" "$T/etc/banana/retroarch.cfg"
    else
        printf '%s = "%s"\n' "$1" "$2" >> "$T/etc/banana/retroarch.cfg"
    fi
}

if [ -f "$T/etc/banana/retroarch.cfg" ]; then
    ra_set video_monitor_index 1
    ra_set audio_latency 128
    ra_set video_allow_rotate true
    ra_set video_rotation 1
    ra_set video_font_size 36
fi
