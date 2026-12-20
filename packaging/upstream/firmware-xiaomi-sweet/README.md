# Upstream firmware notes (`firmware-xiaomi-sweet`)

English | [Русский](README.ru.md)

The AW88263S ACF profile `aw882xx_pid_2032_acf.bin` is a proprietary
Awinic/Xiaomi blob and is **not** part of this repository. There are two legal
distribution paths:

1. **Users install it locally** (recommended default, and what the
   `xiaomi-sweet-audio` package expects). The package installs
   `xiaomi-sweet-install-acf`; after extracting the blob from a stock MIUI ROM
   for sweet, the user runs:

   ```sh
   sudo xiaomi-sweet-install-acf /path/to/aw882xx_pid_2032_acf.bin
   ```

   The helper writes it to:
   - `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
   - `/usr/lib/firmware/aw88261_acf.bin` (fallback filename)

2. **Add it to the separate `firmware-xiaomi-sweet` repository** (only if its
   maintainers accept the vendor blob under the same terms as the other
   proprietary firmware files already shipped there,
   `https://github.com/sm7150-mainline/firmware-xiaomi-sweet`). The package
   installs the repository tree relative to `/`, so the file would be placed at:

   ```
   usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin
   ```

   Then bump the `firmware-xiaomi-sweet` `pkgver` in pmaports and install the
   blob on the phone. The fallback `/usr/lib/firmware/aw88261_acf.bin` copy is
   not required if the DTS `firmware-name` above is used.

Do not add the blob to this audio repository or publish it from the package
without checking the vendor licence and local law. See `firmware/README.md` for
extraction instructions from a stock ROM.
