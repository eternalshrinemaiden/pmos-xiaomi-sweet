#!/bin/sh
# Install built audio/SoundWire/WCD9375 modules, kernel image and DTB on the
# phone (run on the phone with sudo). Backups go to $BACKUP_DIR.
# Usage: KDIR=/home/user/kbuild sudo ./scripts/install-modules.sh
# Set INSTALL_KERNEL=0 to leave /boot/vmlinuz untouched.
set -eu

KDIR=${KDIR:-/home/user/kbuild}
KERNEL_RELEASE=${KERNEL_RELEASE:-7.1.0-rc3-sm7150}
MODROOT="/usr/lib/modules/$KERNEL_RELEASE/kernel"
BACKUP_DIR=${BACKUP_DIR:-/home/user/kbackup/repo-install}
INSTALL_KERNEL=${INSTALL_KERNEL:-1}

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

for rel in \
    sound/soc/codecs/snd-soc-aw88261.ko \
    sound/soc/codecs/snd-soc-wcd937x.ko \
    sound/soc/codecs/snd-soc-wcd937x-sdw.ko \
    sound/soc/codecs/snd-soc-wcd-common.ko \
    sound/soc/codecs/snd-soc-wcd-mbhc.ko \
    sound/soc/codecs/snd-soc-wcd-classh.ko \
    sound/soc/codecs/snd-soc-lpass-macro-common.ko \
    sound/soc/codecs/snd-soc-lpass-va-macro.ko \
    sound/soc/codecs/snd-soc-lpass-tx-macro.ko \
    sound/soc/codecs/snd-soc-lpass-rx-macro.ko \
    drivers/soundwire/soundwire-bus.ko \
    drivers/soundwire/soundwire-qcom.ko \
    sound/soc/qcom/qdsp6/q6asm.ko \
    sound/soc/qcom/qdsp6/snd-q6dsp-common.ko \
    sound/soc/qcom/qdsp6/q6asm-dai.ko \
    sound/soc/qcom/qdsp6/q6afe.ko \
    sound/soc/qcom/qdsp6/q6core.ko \
    sound/soc/qcom/qdsp6/q6routing.ko \
    sound/soc/qcom/qdsp6/q6voice-common.ko \
    sound/soc/qcom/qdsp6/q6mvm.ko \
    sound/soc/qcom/qdsp6/q6cvp.ko \
    sound/soc/qcom/qdsp6/q6cvs.ko \
    sound/soc/qcom/qdsp6/q6voice.ko \
    sound/soc/qcom/qdsp6/q6voice-dai.ko \
    sound/soc/qcom/snd-soc-sm8250.ko \
    drivers/remoteproc/qcom_q6v5.ko \
    drivers/watchdog/qcom-wdt.ko
do
    install_module "$rel"
done

if [ "$INSTALL_KERNEL" = 1 ]; then
    KERNEL_SRC="$KDIR/arch/arm64/boot/vmlinuz.efi"
    if [ ! -f "$KERNEL_SRC" ]; then
        echo "Missing $KERNEL_SRC (run scripts/build-modules.sh with BUILD_KERNEL=1)" >&2
        exit 1
    fi
    if [ -f /boot/vmlinuz ]; then
        cp -a /boot/vmlinuz "$BACKUP_DIR/vmlinuz.orig"
    fi
    install -m 700 "$KERNEL_SRC" /boot/vmlinuz
    echo "Installed /boot/vmlinuz"
fi

DTB_SRC="$KDIR/arch/arm64/boot/dts/qcom/sm7150-xiaomi-sweet.dtb"
DTB_DST=/boot/dtbs/qcom/sm7150-xiaomi-sweet.dtb
if [ -f "$DTB_DST" ]; then
    cp -a "$DTB_DST" "$BACKUP_DIR/sm7150-xiaomi-sweet.dtb.orig"
fi
install -m 700 "$DTB_SRC" "$DTB_DST"
echo "Installed $DTB_DST"

depmod -a "$KERNEL_RELEASE"

echo "Done. Reboot the phone to load the new kernel, DTB and modules."
