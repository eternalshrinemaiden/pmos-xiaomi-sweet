#!/bin/sh
# Install built audio modules and DTB on the phone (run on the phone with sudo).
# Usage: KDIR=/home/user/kbuild sudo ./scripts/install-modules.sh
set -eu

KDIR=${KDIR:-/home/user/kbuild}
KERNEL_RELEASE=${KERNEL_RELEASE:-7.1.0-rc3-sm7150}
MODROOT="/usr/lib/modules/$KERNEL_RELEASE/kernel"
BACKUP_DIR=${BACKUP_DIR:-/home/user/kbackup/repo-install}

if [ "$(id -u)" -ne 0 ]; then
    echo "Run as root (sudo)" >&2
    exit 1
fi

mkdir -p "$BACKUP_DIR"

install_module() {
    rel=$1
    src="$KDIR/$rel"
    dst="$MODROOT/$rel.zst"
    name=$(basename "$rel" .ko)

    if [ ! -f "$src" ]; then
        echo "Missing $src (run scripts/build-modules.sh first)" >&2
        exit 1
    fi

    if [ -f "$dst" ]; then
        cp -a "$dst" "$BACKUP_DIR/$name.ko.zst.orig"
    fi

    tmp="/tmp/$name.ko.zst"
    zstd -19 -f "$src" -o "$tmp"
    install -m 644 "$tmp" "$dst"
    rm -f "$tmp"
    echo "Installed $dst"
}

install_module sound/soc/codecs/snd-soc-aw88261.ko
install_module sound/soc/qcom/qdsp6/q6asm.ko
install_module sound/soc/qcom/qdsp6/q6asm-dai.ko
install_module sound/soc/qcom/snd-soc-sm8250.ko

DTB_SRC="$KDIR/arch/arm64/boot/dts/qcom/sm7150-xiaomi-sweet.dtb"
DTB_DST=/boot/dtbs/qcom/sm7150-xiaomi-sweet.dtb
if [ -f "$DTB_DST" ]; then
    cp -a "$DTB_DST" "$BACKUP_DIR/sm7150-xiaomi-sweet.dtb.orig"
fi
install -m 644 "$DTB_SRC" "$DTB_DST"
echo "Installed $DTB_DST"

depmod -a "$KERNEL_RELEASE"

echo "Done. Reboot the phone to load the new DTB and modules."
