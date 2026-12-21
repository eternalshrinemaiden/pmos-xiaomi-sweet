#!/bin/sh
# Install UCM configuration, AW88263S ACF firmware and suspend fixes on the phone (run with sudo).
# The ACF binary is generated from the open register table in firmware/acf/; a
# stock vendor blob is not needed. Set ARTIFACTS_FW=/path/to/file.bin to install
# an externally supplied ACF file instead.
set -eu

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
ACF_SRC=${ACF_SRC:-$REPO_DIR/firmware/acf/aw882xx_pid_2032_acf.txt}

if [ "$(id -u)" -ne 0 ]; then
    echo "Run as root (sudo)" >&2
    exit 1
fi

install -d /usr/share/alsa/ucm2/Xiaomi/sweet
install -m 644 "$REPO_DIR/ucm/Xiaomi/sweet/HiFi.conf" \
    /usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf
install -m 644 "$REPO_DIR/ucm/Xiaomi/sweet/VoiceCall.conf" \
    /usr/share/alsa/ucm2/Xiaomi/sweet/VoiceCall.conf
install -m 644 "$REPO_DIR/ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf" \
    /usr/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf

# q6voiced: opens the hostless CS-Voice PCM (hw:0,4) when a call is active.
install -d /etc/conf.d
install -m 644 "$REPO_DIR/voice/q6voiced" /etc/conf.d/q6voiced

TMP_ACF=
cleanup() {
    if [ -n "$TMP_ACF" ]; then
        rm -f "$TMP_ACF"
    fi
}
trap cleanup EXIT

if [ -n "${ARTIFACTS_FW:-}" ]; then
    FW=$ARTIFACTS_FW
    if [ ! -f "$FW" ]; then
        echo "ACF file not found: $FW" >&2
        exit 1
    fi
else
    if ! command -v python3 >/dev/null 2>&1; then
        echo "python3 is required to build the ACF firmware from $ACF_SRC." >&2
        echo "Install python3, or set ARTIFACTS_FW=/path/to/aw882xx_pid_2032_acf.bin." >&2
        exit 1
    fi
    TMP_ACF=$(mktemp /tmp/aw882xx_pid_2032_acf.XXXXXX)
    python3 "$REPO_DIR/scripts/mk-acf.py" "$ACF_SRC" -o "$TMP_ACF"
    FW=$TMP_ACF
fi

install -d /usr/lib/firmware/qcom/sm7150/xiaomi/sweet
install -m 644 "$FW" /usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin
# Compatibility filename used if the DTS does not specify firmware-name.
install -m 644 "$FW" /usr/lib/firmware/aw88261_acf.bin

# Suspend/resume and SoundWire runtime-PM fixes for sweet (BT UART wake abort,
# ADSP sensorspd rearm, keep SoundWire controllers active to avoid broken
# command reads after runtime autosuspend).
install -d /etc/udev/rules.d /usr/lib/systemd/system-sleep
install -m 644 "$REPO_DIR/suspend/91-bt-uart-no-wakeup.rules" \
    /etc/udev/rules.d/91-bt-uart-no-wakeup.rules
install -m 644 "$REPO_DIR/suspend/92-sdw-no-pm.rules" \
    /etc/udev/rules.d/92-sdw-no-pm.rules
install -m 755 "$REPO_DIR/suspend/50-adsp-sensorspd.sh" \
    /usr/lib/systemd/system-sleep/50-adsp-sensorspd.sh
if [ -w /sys/bus/platform/devices/88c000.serial/power/wakeup ]; then
    echo disabled > /sys/bus/platform/devices/88c000.serial/power/wakeup || true
fi
if command -v udevadm >/dev/null 2>&1; then
    udevadm control --reload || true
fi

echo "Installed UCM config, AW88263S ACF firmware and suspend fixes."
