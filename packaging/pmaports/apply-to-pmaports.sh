#!/bin/sh
# Copy the pmaports overlay into an existing pmaports checkout.
# Usage: packaging/pmaports/apply-to-pmaports.sh /path/to/pmaports
set -eu

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 /path/to/pmaports" >&2
    exit 1
fi

pmaports=$1
if [ ! -d "$pmaports/device/community" ]; then
    echo "Not a pmaports checkout: $pmaports" >&2
    exit 1
fi

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

kernel_dir=$pmaports/device/community/linux-postmarketos-qcom-sm7150
mkdir -p "$kernel_dir"
if [ -f "$kernel_dir/APKBUILD" ]; then
    cp -a "$kernel_dir/APKBUILD" "$kernel_dir/APKBUILD.pre-xiaomi-sweet.bak"
    echo "Backed up existing kernel APKBUILD to APKBUILD.pre-xiaomi-sweet.bak"
fi
cp -a "$here/device/community/linux-postmarketos-qcom-sm7150/." "$kernel_dir/"

cp -a "$here/device/community/xiaomi-sweet-audio" \
    "$pmaports/device/community/"

echo "Overlay installed into $pmaports"
echo "Build with:"
echo "  pmbootstrap build linux-postmarketos-qcom-sm7150 xiaomi-sweet-audio"
