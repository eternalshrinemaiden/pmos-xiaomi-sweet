#!/bin/sh
# Build audio modules and DTB on the phone
# Usage: KDIR=/home/user/kbuild ./scripts/build-modules.sh
set -eu

KDIR=${KDIR:-/home/user/kbuild}
JOBS=${JOBS:-$(nproc 2>/dev/null || echo 4)}

cd "$KDIR"

export KBUILD_MODPOST_WARN=1

echo "==> Building audio modules in $KDIR"
make LLVM=1 ARCH=arm64 -j"$JOBS" \
    sound/soc/codecs/snd-soc-aw88261.ko \
    sound/soc/qcom/qdsp6/q6asm.ko \
    sound/soc/qcom/qdsp6/q6asm-dai.ko \
    sound/soc/qcom/snd-soc-sm8250.ko

echo "==> Building device tree blobs"
make LLVM=1 ARCH=arm64 -j"$JOBS" dtbs

echo "==> Done"
ls -l \
    sound/soc/codecs/snd-soc-aw88261.ko \
    sound/soc/qcom/qdsp6/q6asm.ko \
    sound/soc/qcom/qdsp6/q6asm-dai.ko \
    sound/soc/qcom/snd-soc-sm8250.ko \
    arch/arm64/boot/dts/qcom/sm7150-xiaomi-sweet.dtb
