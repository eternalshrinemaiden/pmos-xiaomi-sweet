# AW88263S ACF firmware (proprietary vendor blob)

English | [Русский](README.ru.md)

The AW88263S ACF profile (`aw882xx_pid_2032_acf.bin`, chip ID `0x2032`, 1304 bytes)
is a proprietary vendor firmware blob from Awinic / Xiaomi. It is **not**
distributed in this repository and is **not covered** by the repository's open
source licenses.

## Legal note

You may extract the file from a stock Xiaomi Redmi Note 10 Pro (sweet) ROM that
you legally own / are entitled to use, for interoperability with your own device.
Redistribution or public hosting of the blob may be restricted by the vendor's
terms and by copyright law; this repository therefore does not include it.
Rules vary by jurisdiction; if in doubt, do not redistribute the blob and keep
it on your own device/private backup only.

## How to extract it legally from your own stock ROM

1. Download the stock MIUI fastboot ROM for `sweet` (for example Global
   `V14.0.8.0.TKFMIXM`; see `docs/resources.md` for links and checksums).
2. Run the extraction helper from this repository:

   ```sh
   ./scripts/extract-stock-audio.sh \
       /path/to/sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz \
       artifacts/stock-extract
   ```

   The helper extracts `vendor-audio/firmware/awinic/aw882xx_pid_2032_acf.bin`
   (among other vendor audio files).
3. Place the ACF blob in the local ignored directory used by the installer:

   ```sh
   mkdir -p artifacts/firmware
   cp artifacts/stock-extract/vendor-audio/firmware/awinic/aw882xx_pid_2032_acf.bin \
      artifacts/firmware/aw882xx_pid_2032_acf.bin
   ```

   Alternatively pass its path explicitly when installing:
   `ARTIFACTS_FW=/path/to/aw882xx_pid_2032_acf.bin sudo ./scripts/install-configs.sh`

   If the `xiaomi-sweet-audio` package from `packaging/pmaports/` is installed,
   you can install the extracted blob directly with its helper:

   ```sh
   sudo xiaomi-sweet-install-acf /path/to/aw882xx_pid_2032_acf.bin
   ```

4. Install UCM configs and firmware:

   ```sh
   sudo ./scripts/install-configs.sh
   ```

The installer copies the blob to:

- `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
- `/usr/lib/firmware/aw88261_acf.bin` (fallback filename)

and sets permissions to `0644`.
