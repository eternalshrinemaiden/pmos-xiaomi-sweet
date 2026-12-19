# Install UCM configuration and AW88263S ACF firmware on the phone (run on the phone with sudo).
set -eu

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

if [ "$(id -u)" -ne 0 ]; then
    echo "Run as root (sudo)" >&2
    exit 1
fi

install -d /usr/share/alsa/ucm2/Xiaomi/sweet
install -m 644 "$REPO_DIR/ucm/Xiaomi/sweet/HiFi.conf" \
    /usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf
install -m 644 "$REPO_DIR/ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf" \
    /usr/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf

FW=${ARTIFACTS_FW:-$REPO_DIR/artifacts/firmware/aw882xx_pid_2032_acf.bin}
if [ ! -f "$FW" ]; then
    FW="$REPO_DIR/artifacts/stock-extract/vendor-audio/firmware/awinic/aw882xx_pid_2032_acf.bin"
fi
if [ ! -f "$FW" ]; then
    FW="$REPO_DIR/artifacts/work/vendor-audio/firmware/awinic/aw882xx_pid_2032_acf.bin"
fi
if [ ! -f "$FW" ]; then
    echo "AW88263S ACF firmware not found." >&2
    echo "Extract it from your own stock ROM with scripts/extract-stock-audio.sh" >&2
    echo "and place it at artifacts/firmware/aw882xx_pid_2032_acf.bin," >&2
    echo "or set ARTIFACTS_FW=/path/to/aw882xx_pid_2032_acf.bin." >&2
    echo "See firmware/README.md for details." >&2
    exit 1
fi

install -d /usr/lib/firmware/qcom/sm7150/xiaomi/sweet
install -m 644 "$FW" /usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin
# Compatibility filename used if the DTS does not specify firmware-name.
install -m 644 "$FW" /usr/lib/firmware/aw88261_acf.bin

echo "Installed UCM config and AW88263S ACF firmware."
