#!/bin/sh
# Build audio/SoundWire/WCD9375 modules, DTB and (optionally) the kernel image
# on the phone. The LPASS pinctrl fix (0014) is built-in, so a fresh install
# also needs vmlinuz.efi; set BUILD_KERNEL=0 to skip it during module iteration.
# Usage: KDIR=/home/user/kbuild ./scripts/build-modules.sh
set -eu

KDIR=${KDIR:-/home/user/kbuild}
JOBS=${JOBS:-$(nproc 2>/dev/null || echo 4)}
BUILD_KERNEL=${BUILD_KERNEL:-1}

cd "$KDIR"

export KBUILD_MODPOST_WARN=1

MODULES="
sound/soc/codecs/snd-soc-aw88261.ko
sound/soc/codecs/snd-soc-wcd937x.ko
sound/soc/codecs/snd-soc-wcd937x-sdw.ko
sound/soc/codecs/snd-soc-wcd-common.ko
sound/soc/codecs/snd-soc-wcd-mbhc.ko
sound/soc/codecs/snd-soc-wcd-classh.ko
sound/soc/codecs/snd-soc-lpass-macro-common.ko
sound/soc/codecs/snd-soc-lpass-va-macro.ko
sound/soc/codecs/snd-soc-lpass-tx-macro.ko
sound/soc/codecs/snd-soc-lpass-rx-macro.ko
drivers/soundwire/soundwire-bus.ko
drivers/soundwire/soundwire-qcom.ko
sound/soc/qcom/qdsp6/q6asm.ko
sound/soc/qcom/qdsp6/snd-q6dsp-common.ko
sound/soc/qcom/qdsp6/q6asm-dai.ko
sound/soc/qcom/qdsp6/q6afe.ko
sound/soc/qcom/qdsp6/q6core.ko
sound/soc/qcom/qdsp6/q6routing.ko
sound/soc/qcom/qdsp6/q6voice-common.ko
sound/soc/qcom/qdsp6/q6mvm.ko
sound/soc/qcom/qdsp6/q6cvp.ko
sound/soc/qcom/qdsp6/q6cvs.ko
sound/soc/qcom/qdsp6/q6voice.ko
sound/soc/qcom/qdsp6/q6voice-dai.ko
sound/soc/qcom/snd-soc-sm8250.ko
drivers/remoteproc/qcom_q6v5.ko
drivers/watchdog/qcom-wdt.ko
"

echo "==> Building audio modules in $KDIR"
# shellcheck disable=SC2086
make LLVM=1 ARCH=arm64 -j"$JOBS" $MODULES

if [ "$BUILD_KERNEL" = 1 ]; then
    echo "==> Building kernel image (vmlinuz.efi; LPASS pinctrl fix is built-in)"
    make LLVM=1 ARCH=arm64 -j"$JOBS" vmlinuz.efi
fi

echo "==> Building device tree blobs"
make LLVM=1 ARCH=arm64 -j"$JOBS" dtbs

echo "==> Done"
# shellcheck disable=SC2086
ls -l $MODULES arch/arm64/boot/dts/qcom/sm7150-xiaomi-sweet.dtb
if [ "$BUILD_KERNEL" = 1 ]; then
    ls -l arch/arm64/boot/vmlinuz.efi
fi
