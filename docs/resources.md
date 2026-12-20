# Resources and links

English | [Русский](resources.ru.md)

Large files and extracted working copies are kept in `artifacts/` (gitignored); this file
lists where they came from.

## Stock Xiaomi MIUI fastboot ROM (sweet)

- File: `sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz`
- Size: 7,075,378,480 bytes (~6.6 GiB), MD5 `86d031c6926ef5ae5296ef2e412c0156`
- Primary CDN: `https://cdnorg.d.miui.com/V14.0.8.0.TKFMIXM/sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz`
- Mirror: `https://bn.d.miui.com/V14.0.8.0.TKFMIXM/sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz`
- Recovery ROM alternative (4.1 GB): `https://cdnorg.d.miui.com/V14.0.8.0.TKFMIXM/miui_SWEETGlobal_V14.0.8.0.TKFMIXM_3e19ed98ed_13.0.zip`
  (MD5 `3e19ed98edfbc83244098ace50e3255a`)

## Source trees / firmware

- Kernel: `https://github.com/sm7150-mainline/linux` (tag `v7.1_rc3` used here;
  archive `https://github.com/sm7150-mainline/linux/archive/refs/tags/v7.1_rc3.tar.gz`)
- ALSA UCM: `https://github.com/sm7150-mainline/alsa-ucm-conf`
  (branches `master` and `wcd`)
- Firmware sweet: `https://github.com/sm7150-mainline/firmware-xiaomi-sweet`
- Stock kernel source: `https://github.com/MiCode/Xiaomi_Kernel_OpenSource`
  (branch `sweet-r-oss`)
- SM7150 audio bring-up reference: `https://github.com/woodyst/surya-pmos`
  - patch `0005`: `sm8250: call set_fmt() on every codec DAI in a BE link`
- Q6ASM reset/wrap patches reference: `https://github.com/m0s4ik/thinksmart-view-debian`
  (`driver/q6asm/README.md`)

## Upstream discussions

- Awinic AW88261 fixes/cleanup series (Val Packett, v2):
  - `https://lkml.iu.edu/2605.2/04161.html` — 1/7 support changing sample rate and bit width
  - `https://lkml.iu.edu/2605.2/04162.html` — 2/7 TDM support
  - `https://lkml.iu.edu/2605.2/04165.html` — 3/7 reduce log spam
  - `https://lkml.iu.edu/2605.2/04163.html` — 4/7 remove fade in/out on start/stop
  - `https://lkml.iu.edu/2605.2/04166.html` — 5/7 remove async start
  - `https://lkml.iu.edu/2605.2/04167.html` — 6/7 fix incorrect masks for boost regs
  - `https://lkml.iu.edu/2605.2/04168.html` — 7/7 make volume control usable
- Q6ASM upstream fixes:
  - `54e89fab723d` — Reset PCM positions when preparing a stream
  - `222d04cf55bc` — wrap the position of a full ring to 0
  - `https://github.com/m0s4ik/thinksmart-view-debian/blob/main/driver/q6asm/README.md`
- Awinic product page (datasheet/driver): `https://www.awinic.com/en/productDetail/AW88263SCSR`

## Tools used

- `pmbootstrap` 3.13.0
- Alpine `clang` 22.1.3 / `lld` / `llvm`, `make`, `bison`, `flex`, `bc`, `perl`,
  `openssl-dev`, `elfutils-dev`, `zstd`, `kmod`, `pahole`, `xz`, `cpio`, `dtc`
- `alsa-utils`, `pipewire`, `pipewire-pulse`, `wireplumber`
- `simg2img`, `lpunpack`, `7z`, `dtc` on the host for stock ROM extraction
