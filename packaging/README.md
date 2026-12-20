# Distribution and packaging

English | [Русский](README.ru.md)

This directory contains the packaging pieces for distributing xiaomi-sweet audio
support to other postmarketOS users without manual kernel patching.

There are three layers:

1. **Kernel** — `patches/linux/0001..0004` add AW88263S support to `aw88261`,
   Q6ASM stream reset/wrap fixes, `set_fmt()` for all codecs in a BE link, and the
   sweet DTS audio nodes.
2. **Userspace UCM** — `ucm/` contains the ALSA UCM2 configuration for the
   `Redmi Note 10 Pro` sound card (stereo speakers, channel mapping left→top and
   right→bottom).
3. **ACF firmware** — `aw882xx_pid_2032_acf.bin` is a proprietary Awinic/Xiaomi
   blob. It is not included in this repository and is not redistributed; users
   must extract it from their own stock MIUI ROM.

## pmaports overlay

`packaging/pmaports/` is a self-contained overlay for a pmaports checkout
(postmarketOS or the Nura fork, tested against pmaports `main` as of
2026-12-20):

- `device/community/linux-postmarketos-qcom-sm7150/` — the kernel package
  APKBUILD with the four audio patches listed in `source`/`sha512sums`, plus the
  patches and `config-postmarketos-qcom-sm7150.aarch64`. `pkgrel` is bumped to
  `2`.
- `device/community/xiaomi-sweet-audio/` — add-on package `xiaomi-sweet-audio`
  that installs:
  - `/usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf`
  - `/usr/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`
  - `/usr/bin/xiaomi-sweet-install-acf` — helper to install a user-extracted
    ACF blob into `/usr/lib/firmware/...`.

Apply it to a pmaports checkout:

```sh
# clone pmaports first if needed, then:
packaging/pmaports/apply-to-pmaports.sh /path/to/pmaports
```

The script backs up an existing kernel `APKBUILD` to
`APKBUILD.pre-xiaomi-sweet.bak` before replacing it. The overlay is based on the
pmaports state from 2026-12-20; if upstream pmaports has moved significantly,
merge the patch list into the newer `APKBUILD` instead of overwriting it.

Build packages with pmbootstrap (`deviceinfo_codename` is `qcom-sm7150`):

```sh
pmbootstrap build linux-postmarketos-qcom-sm7150
pmbootstrap build xiaomi-sweet-audio
```

Then deploy them through your usual pmbootstrap workflow (`pmbootstrap install`
or an APK repository) and install the proprietary firmware on the device:

```sh
# on the phone, with the ACF file extracted from your own stock ROM
sudo xiaomi-sweet-install-acf /path/to/aw882xx_pid_2032_acf.bin
sudo reboot
```

For a public repository, the packages need to be built and published (for
example via `pmbootstrap` + a signed APK index) or submitted to pmaports as a
merge request. The firmware blob should be handled by users or by a separate
legal process; do not add it to this repository.

## Upstream submission

Ready-to-copy files and notes for upstream repositories are in
`packaging/upstream/`:

- `upstream/linux/` — mapping of each kernel patch to the relevant upstream
  series/commits and what to submit to `sm7150-mainline/linux` / mainline.
- `upstream/alsa-ucm-conf/` — the two UCM files arranged for the
  `sm7150-mainline/alsa-ucm-conf` (or upstream `alsa-ucm-conf`) tree.
- `upstream/firmware-xiaomi-sweet/` — notes on optionally adding the ACF blob to
  the separate `firmware-xiaomi-sweet` repository, if its maintainers accept it.

## Checks

`make check-packaging` verifies that the files copied into `packaging/` match
the canonical `patches/linux/` and `ucm/` sources. Run it after changing those
files and update the `sha512sums` in the add-on `APKBUILD` if needed.
