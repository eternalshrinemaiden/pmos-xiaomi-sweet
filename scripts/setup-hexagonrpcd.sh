#!/bin/sh
# Build and install a hexagonrpcd with writable sensor-registry support on
# xiaomi-sweet, mount the Android persist partition at /mnt/vendor/persist and
# point the ADSP rootpd/sensorspd services at the real sensor registry.
#
# Why: stock hexagonrpcd 0.4.0 serves a read-only sensor registry snapshot, so
# the ADSP's SNS_REG_INIT fails, the sensor_process PD watchdog fires ~50 s
# after boot and resets the ADSP. Once WCD9375/SoundWire is in use this takes
# the sound card down until reboot (EBUSY on component re-probe). With a
# writable persist registry the ADSP completes sensor init and the card stays.
#
# Run on the phone as root: sudo ./scripts/setup-hexagonrpcd.sh
# Requires: meson, samurai/ninja, clang (or cc with aarch64 target), linux-headers,
# curl (or a pre-downloaded source tarball via HEXAGONRPC_TARBALL=...).
set -eu

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
PATCH_DIR="$REPO_DIR/packaging/hexagonrpcd"
COMMIT=9f987970f9bc3e72081b7966a1f4e766ce6af6f7
URL="https://github.com/z3ntu/hexagonrpc/archive/$COMMIT.tar.gz"
BUILD_ROOT=${BUILD_ROOT:-/home/user/hexagonrpc-build}
BACKUP_DIR=${BACKUP_DIR:-/home/user/kbackup/hexagonrpcd}
TARBALL=${HEXAGONRPC_TARBALL:-/home/user/hexagonrpc.tar.gz}
FW_DIR=/usr/share/qcom/sm7150/Xiaomi/sweet
PERSIST_DIR=/mnt/vendor/persist
REGISTRY_DIR="$PERSIST_DIR/sensors/registry/"

if [ "$(id -u)" -ne 0 ]; then
    echo "Run as root (sudo)" >&2
    exit 1
fi

for cmd in meson patch; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Missing $cmd. Install build tools first: apk add meson samurai linux-headers" >&2
        exit 1
    fi
done
if ! command -v clang >/dev/null 2>&1 && ! command -v cc >/dev/null 2>&1; then
    echo "Missing C compiler (clang or cc)" >&2
    exit 1
fi
if [ ! -d "$FW_DIR/sensors/registry" ]; then
    echo "Firmware sensor registry not found: $FW_DIR/sensors/registry" >&2
    exit 1
fi

if [ ! -f "$TARBALL" ]; then
    echo "==> Downloading hexagonrpc $COMMIT"
    if command -v curl >/dev/null 2>&1; then
        curl -fL "$URL" -o "$TARBALL"
    elif command -v wget >/dev/null 2>&1; then
        wget -O "$TARBALL" "$URL"
    else
        echo "Neither curl nor wget available; download $URL to $TARBALL" >&2
        exit 1
    fi
fi

echo "==> Building patched hexagonrpcd in $BUILD_ROOT"
rm -rf "$BUILD_ROOT"
mkdir -p "$BUILD_ROOT"
tar xzf "$TARBALL" -C "$BUILD_ROOT"
SRC="$BUILD_ROOT/hexagonrpc-$COMMIT"
for p in "$PATCH_DIR"/000[1-6]-*.patch; do
    echo "    applying $(basename "$p")"
    patch -d "$SRC" -p1 < "$p"
done
(
    cd "$SRC"
    if command -v clang >/dev/null 2>&1; then
        CC=clang meson setup build -Db_lto=false
    else
        meson setup build -Db_lto=false
    fi
    meson compile -C build
)

echo "==> Installing patched hexagonrpcd and libhexagonrpc"
mkdir -p "$BACKUP_DIR"
[ -f /usr/bin/hexagonrpcd ] && cp -a /usr/bin/hexagonrpcd "$BACKUP_DIR/hexagonrpcd.orig"
[ -f /usr/lib/libhexagonrpc.so.0.4 ] && cp -a /usr/lib/libhexagonrpc.so.0.4 "$BACKUP_DIR/libhexagonrpc.so.0.4.orig"
install -m 755 "$SRC/build/hexagonrpcd/hexagonrpcd" /usr/bin/hexagonrpcd
install -m 755 "$SRC/build/libhexagonrpc/libhexagonrpc.so.0.4" /usr/lib/libhexagonrpc.so.0.4

echo "==> Setting up persist mount"
mkdir -p "$PERSIST_DIR"
cat >/etc/systemd/system/mnt-vendor-persist.mount <<'EOF'
[Unit]
Description=Android persist partition under vendor
[Mount]
What=/dev/disk/by-partlabel/persist
Where=/mnt/vendor/persist
Type=ext4
Options=defaults
[Install]
WantedBy=local-fs.target
EOF

echo "==> Installing hexagonrpcd drop-ins"
mkdir -p /etc/systemd/system/hexagonrpcd-adsp-rootpd.service.d \
         /etc/systemd/system/hexagonrpcd-adsp-sensorspd.service.d
cat >/etc/systemd/system/hexagonrpcd-adsp-rootpd.service.d/override.conf <<EOF
[Unit]
RequiresMountsFor=/mnt/vendor/persist

[Service]
ExecStart=
ExecStart=/usr/bin/hexagonrpcd -f /dev/fastrpc-adsp -d adsp -R $FW_DIR -P $REGISTRY_DIR
EOF
cat >/etc/systemd/system/hexagonrpcd-adsp-sensorspd.service.d/override.conf <<EOF
[Unit]
RequiresMountsFor=/mnt/vendor/persist

[Service]
ExecStart=
ExecStart=/usr/bin/hexagonrpcd -f /dev/fastrpc-adsp -d adsp -s -R $FW_DIR -P $REGISTRY_DIR
EOF
# RootPD must finish its FastRPC INIT_ATTACH before sensorspd attaches to the
# sensor PD. If both attach concurrently, the ADSP sensor_process PD stalls
# during initialization in roughly half of boots (USER-PD DOG ~53 s after
# boot). Serializing with a 1 s pause before sensorspd fixed 10/10 boots.
rm -f /etc/systemd/system/hexagonrpcd-adsp-sensorspd.service.d/wait-rootpd.conf
cat >/etc/systemd/system/hexagonrpcd-adsp-sensorspd.service.d/wait-rootpd.conf <<'EOF'
[Unit]
After=hexagonrpcd-adsp-rootpd.service

[Service]
ExecStartPre=/bin/sleep 1
EOF

# Keep the original multi-user ordering: starting these before sysinit can block
# boot if /dev/fastrpc-adsp is delayed.
systemctl daemon-reload
systemctl enable mnt-vendor-persist.mount
systemctl unmask hexagonrpcd-adsp-rootpd.service hexagonrpcd-adsp-sensorspd.service
systemctl disable hexagonrpcd-adsp-rootpd.service hexagonrpcd-adsp-sensorspd.service >/dev/null 2>&1 || true
rm -f /etc/systemd/system/hexagonrpcd-adsp-rootpd.service.d/early.conf \
      /etc/systemd/system/hexagonrpcd-adsp-sensorspd.service.d/early.conf \
      /etc/systemd/system/sysinit.target.wants/hexagonrpcd-adsp-rootpd.service \
      /etc/systemd/system/sysinit.target.wants/hexagonrpcd-adsp-sensorspd.service \
      /usr/local/sbin/hexagonrpcd-wait
systemctl enable hexagonrpcd-adsp-rootpd.service hexagonrpcd-adsp-sensorspd.service
systemctl daemon-reload

if ! mountpoint -q "$PERSIST_DIR"; then
    mount /dev/disk/by-partlabel/persist "$PERSIST_DIR" || true
fi
if mountpoint -q "$PERSIST_DIR"; then
    # The ADSP's sensor registry is owned by Android uid 1000 while hexagonrpcd
    # runs as the fastrpc user; grant read+write to others on the registry tree.
    chmod -R a+rwX "$PERSIST_DIR/sensors"
fi

echo "Installed patched hexagonrpcd, persist mount unit and ADSP drop-ins."
echo "Reboot to start cleanly; verify with: cat /proc/asound/cards"
