#!/bin/sh
# Extract audio-relevant files and stock DTS from a MIUI fastboot ROM.
# Requires: tar, simg2img, lpunpack, 7z, dtc, python3 (host tools).
# Usage: ./scripts/extract-stock-audio.sh <sweet_global_images_*.tgz> <output_dir>
set -eu

ROM=${1:?Usage: $0 <MIUI fastboot ROM tgz> <output_dir>}
OUT=${2:?Usage: $0 <MIUI fastboot ROM tgz> <output_dir>}

mkdir -p "$OUT"
tar -xzf "$ROM" -C "$OUT"

IMAGES=$(find "$OUT" -type d -name images | head -n 1)
if [ -z "$IMAGES" ]; then
    echo "images/ not found in archive" >&2
    exit 1
fi

echo "==> Extracting vendor audio files"
mkdir -p "$OUT/vendor-audio"
simg2img "$IMAGES/super.img" "$OUT/super.raw.img"
lpunpack -p vendor "$OUT/super.raw.img" "$OUT/partitions" 2>/dev/null || {
    mkdir -p "$OUT/partitions"
    lpunpack -p vendor "$OUT/super.raw.img" "$OUT/partitions"
}
7z x "$OUT/partitions/vendor.img" -o"$OUT/vendor-audio" -y \
    'etc/mixer_paths*' 'etc/audio_platform_info*' 'etc/acdbdata/*' \
    'etc/audio/*' 'firmware/awinic/*' 'lib/modules/audio_*.ko' \
    'lib64/hw/audio.primary.sm6150.so' >/dev/null

echo "==> Extracting stock DTBO overlays"
mkdir -p "$OUT/stock-dtbo" "$OUT/stock-dts"
python3 - "$IMAGES/dtbo.img" "$OUT/stock-dtbo" <<'PY'
import os, struct, sys
path, outdir = sys.argv[1], sys.argv[2]
data = open(path, 'rb').read()
magic, total, hdr, esize, count, eoff, page, ver = struct.unpack_from('>8I', data, 0)
for i in range(count):
    size, off, dt_id, rev = struct.unpack_from('>4I', data, eoff + i * esize)
    open(os.path.join(outdir, f'dtbo_{i}_{dt_id:08x}.dtb'), 'wb').write(data[off:off+size])
PY
for f in "$OUT"/stock-dtbo/*.dtb; do
    b=$(basename "$f" .dtb)
    dtc -I dtb -O dts -o "$OUT/stock-dts/$b.dts" "$f" 2>/dev/null || true
done

ACF="$OUT/vendor-audio/firmware/awinic/aw882xx_pid_2032_acf.bin"
if [ -f "$ACF" ]; then
    echo "AW88263S ACF firmware extracted: $ACF"
    echo "Copy it to artifacts/firmware/ or pass ARTIFACTS_FW=... to scripts/install-configs.sh"
fi

echo "Done: see $OUT/vendor-audio and $OUT/stock-dts"
