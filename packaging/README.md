# Distribution and packaging

English | [Русский](README.ru.md)

This directory contains the packaging pieces for distributing xiaomi-sweet audio
support to other postmarketOS users without manual kernel patching.

There are four layers:

1. **Kernel** — `patches/linux/0001..0022` add AW88263S support to `aw88261`
   (including the remaining upstream v2 TDM/log/fade/sync-start patches), Q6ASM
   reset/wrap and Q6AFE debug-printk fixes, `set_fmt()` for all codecs in a BE
   link, the sweet DTS audio nodes, handover log deduplication, a `qcom_wdt`
   suspend fix for boot-enabled watchdogs, the WCD9375/SoundWire microphone
   bring-up (LPASS macros, SWR controllers, reset pinctrl, 1.8 V rails, capture
   DAI link), WCD9375 headphone playback (`WCD Playback` + HP routing), the RX
   SWR `gpio5` pinctrl fix, a `q6dsp-lpass-clocks` NULL-drvdata guard and the
   ADC2/headset-mic `TX SWR_ADC0` routing. The LPASS pinctrl fixes (`0014`/`0020`)
   are built-in.
2. **Userspace UCM** — `ucm/` contains the ALSA UCM2 configuration for the
   `Redmi Note 10 Pro` sound card (stereo speakers, channel mapping left→top and
   right→bottom, WCD9375 `Headphones` with jack detection/auto-switch, plus
   WCD9375 `Mic` and `Headset Mic` devices on `MultiMedia3`).
3. **ACF firmware config** — the vendor `aw882xx_pid_2032_acf.bin` blob is
   replaced by a decoded register table in `firmware/acf/` and a generator
   (`scripts/mk-acf.py`) that rebuilds the binary byte-for-byte. The package
   builds and installs it automatically; no stock blob is needed.
4. **Suspend / PM fixes** — `suspend/` contains the udev rules that disable the
   Bluetooth UART wake line and keep the SoundWire controllers out of runtime
   autosuspend, plus the system-sleep hook that rearms
   `hexagonrpcd-adsp-sensorspd` after resume.
5. **Stable ADSP with SoundWire** — `packaging/hexagonrpcd/` +
   `scripts/setup-hexagonrpcd.sh` build a patched `hexagonrpcd` with writable
   sensor-registry support, mount `persist` at `/mnt/vendor/persist` and install
   the rootpd/sensorspd drop-ins. The sensorspd drop-in also waits for rootpd
   (`wait-rootpd.conf`: `After=` + 1 s `ExecStartPre`) to avoid the FastRPC
   attach race that stalled `sensor_process` on ~half of boots. Without the
   patched daemon the ADSP `sensor_process` crash at ~53 s leaves the
   WCD9375/SoundWire card unable to re-probe until reboot.

## pmaports overlay

`packaging/pmaports/` is a self-contained overlay for a pmaports checkout
(postmarketOS or the Nura fork, tested against pmaports `main` as of
2026-12-20):

- `device/community/linux-postmarketos-qcom-sm7150/` — the kernel package
  APKBUILD with all twenty-two patches listed in `source`/`sha512sums`, plus the
  patches and `config-postmarketos-qcom-sm7150.aarch64`. `pkgrel` is bumped to
  `8`. `xiaomi-sweet-audio` is bumped to `pkgrel=8` (Earpiece/Top Mic UCM and
  the SoundWire PM udev rule).
- `device/community/xiaomi-sweet-audio/` — add-on package `xiaomi-sweet-audio`
  that installs:
  - `/usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf`
  - `/usr/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`
  - `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
    and `/usr/lib/firmware/aw88261_acf.bin` — AW88263S ACF firmware built at
    package build time from `aw882xx_pid_2032_acf.txt` (`makedepends="python3"`);
  - `/etc/udev/rules.d/91-bt-uart-no-wakeup.rules` — disables the
    `88c000.serial` wake line that aborts suspend;
  - `/usr/lib/systemd/system-sleep/50-adsp-sensorspd.sh` — restarts
    `hexagonrpcd-adsp-sensorspd` after suspend.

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
or an APK repository) and reboot the phone. The ACF firmware is installed by the
`xiaomi-sweet-audio` package; users do not need to extract the stock blob.

For a public repository, the packages need to be built and published (for
example via `pmbootstrap` + a signed APK index) or submitted to pmaports as a
merge request. Do not add the stock vendor blob to this repository; the open
register table and generator replace it.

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
the canonical `patches/linux/`, `ucm/`, `suspend/`, `firmware/acf/` and
`scripts/mk-acf.py` sources. Run it after changing those files and update the `sha512sums` in the
add-on `APKBUILD` if needed. `make check-acf` rebuilds the ACF binary from the
text table and checks it against a local stock blob if present.
