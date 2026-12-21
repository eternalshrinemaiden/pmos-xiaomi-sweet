# Xiaomi Redmi Note 10 Pro (`xiaomi-sweet`) — audio support for postmarketOS / mainline Linux

English | [Русский](README.ru.md)

Repository with kernel patches, ALSA UCM configuration, packaging overlay, and
install/test scripts that bring up **speaker playback** on Xiaomi Redmi Note 10
Pro (SM7150, codename `sweet`) running postmarketOS with the
`sm7150-mainline` Linux kernel. The AW88263S ACF configuration is included as
a decoded text register table (`firmware/acf/`) with a generator
(`scripts/mk-acf.py`); the vendor blob itself is not redistributed here, see
`firmware/README.md`.

## Status (2026-12-20)

- **Speaker playback works** in both ALSA and PipeWire (tested with phosh on
  postmarketOS v26.06, kernel `7.1.0-rc3-sm7150`, PipeWire backend).
- Both AW88263S amplifiers are wired into the same `PRIMARY_MI2S_RX` DAI link.
- **Stereo verified:** left channel → top speaker (`0x34`), right channel →
  bottom speaker (`0x35`). Both amplifiers work; no DTS channel swap is needed.
- UCM config describes a 2-channel `Speaker` device (`PlaybackChannels 2`);
  hardware amplifier volume is fixed to 340 (−5 dB) and PipeWire controls
  loudness in software.
- Standard 4-tone test (ALSA 440/880, PipeWire 880/440) passes with full-length
  tones and no cut-offs.
- **Suspend/resume works:** 5/5 real s2idle cycles, with the 4-tone test passing
  after every resume. This needs the fixes shipped in `suspend/`: disable the
  Bluetooth UART wake line, stop a boot-enabled `qcom_wdt` watchdog during
  suspend, and restart `hexagonrpcd-adsp-sensorspd` after resume.
- **Log noise reduced:** upstream aw88261 v2 patches `2/7`–`5/7` (TDM, log spam,
  fade removal, synchronous start), `q6afe` debug `printk` removal and
  `dev_err_once` for the repeated handover message; the PLL retry spam is gone.
- **Boot stability:** 10/10 test reboots created the sound card; the old
  `deferred probe pending` messages were diagnosed as benign `-EPROBE_DEFER`.
- **WCD9375 + SoundWire brought up (Phase 3):** LPASS VA/TX/RX macros, `swr1`/`swr2`,
  and WCD9375 are wired in DTS (patches `0013`–`0021`). Capture path
  `AMIC1 → ADC1 → SoundWire TX → DEC0 → MultiMedia3` (`hw:0,2`) works in ALSA and
  PipeWire (`Built-in Microphone`); verified with a 440 Hz speaker-to-mic loopback
  (`scripts/test-microphone.sh`). `WCD Capture` BE uses `TX_CODEC_DMA_TX_3`.
- **Headphones work (Phase 3):** WCD9375 RX playback (`MultiMedia2`/`hw:0,1` →
  `RX_CODEC_DMA_RX_0` → `swr1`/`lpass_rx_macro` → `HPHL`/`HPHR`) with UCM
  `Headphones`, `JackControl "Headphone Jack"`, `JackHWMute "Speaker"` and
  automatic PipeWire sink selection. Verified with a clean 440 Hz tone and GNOME
  volume sounds in the headphones. Required fixes: RX SoundWire pinctrl `gpio5`
  mux (patch `0020`) and keeping the SoundWire controllers out of runtime
  autosuspend (`suspend/92-sdw-no-pm.rules`) because command reads fail after
  resume.
- **Headset microphone works (Phase 3):** TRRS `AMIC2 → ADC2 → SoundWire TX`
  routed via `TX SWR_ADC0` (patch `0022`; the mainline `TX SWR_ADC1` route gave
  digital silence on sweet), MIC BIAS kept at 1.8 V (2.75 V broke MBHC detection).
  UCM `Headset Mic` with `JackControl "Mic Jack"` / `ConflictingDevice ["Mic"]`
  makes PipeWire auto-select `HiFi__Headset_Mic__source` when a headset is
  plugged; verified with a 440 Hz speaker-to-headset-mic loopback. Auto-switch
  Speaker ↔ Headphones was confirmed by the user.
- **Earpiece works (Phase 3):** stock `mixer_paths_overlay_static.xml` routes
  `handset` to the top AW88263S (`0x34`, `aw_dev_0_prof=Receiver`); the stock
  `wsa_macro`/`wsa881x` nodes are disabled on sweet. UCM `Earpiece` switches
  `Speaker Profile Set` to `Receiver`, mutes `Speaker2` (bottom amp) and plays
  the same `hw:0,0`; verified via amp registers (`0x04=0x04c0`, `0x05=0x1140` on
  top, `0x07c0` mute on bottom) and a quiet 440 Hz loopback.
- **Top/upper microphone works (Phase 3):** WCD9375 `AMIC3 -> ADC2 (MUX INP3) ->
  TX SWR_ADC0 -> MultiMedia3`; UCM `Top Mic` exposes it as a separate PipeWire
  source (`scripts/test-top-mic.sh`). Sweet has no DMIC routes in stock; the
  second built-in mic is AMIC3.
- **ADSP crash workaround (fixed):** the `hexagonrpcd` 0.4.0 read-only sensor
  registry made the ADSP `sensor_process` watchdog fire ~53 s after boot; with
  SoundWire active that left the card dead (`failed to instantiate card -16`).
  `scripts/setup-hexagonrpcd.sh` builds the patched daemon, mounts `persist` and
  points the services at the writable registry. The remaining intermittent
  `sensor_process` init stall was a race between the rootpd and sensorspd
  FastRPC `INIT_ATTACH*` calls: starting sensorspd after rootpd with a 1 s pause
  fixed 10/10 test boots. Patch `0021` guards `clk_q6dsp_prepare` against a NULL
  drvdata oops during ADSP recovery. A reboot may also get stuck in systemd
  shutdown; SysRq reboot is safer.
- Not yet implemented: voice-call audio.

## Hardware / topology

- SoC: Qualcomm SM7150 (Snapdragon 732G).
- Amplifiers: two Awinic **AW88263S** on `i2c4`:
  - `0x34` — top speaker (`speaker_amp`, reset GPIO 64, IRQ 93, channel 0) → left
  - `0x35` — bottom speaker (`bot_speaker_amp`, reset GPIO 72, IRQ 56, channel 1) → right
- Playback path: `MultiMedia1` → `PRIMARY_MI2S_RX` → both AW88263S amplifiers.
- ACF configuration for chip ID `0x2032`: `aw882xx_pid_2032_acf.bin` (1304 bytes).
  The decoded register table is tracked at
  `firmware/acf/aw882xx_pid_2032_acf.txt` and `scripts/mk-acf.py` generates the
  binary from it; the stock vendor blob is not tracked in git (see
  `firmware/README.md`).
- WCD9375 codec is wired in the mainline sweet DTS (patches `0015`–`0019`) over
  `swr1`/`swr2`; capture uses `AMIC1`/`ADC1` through `MultiMedia3` (`hw:0,2`),
  headphone playback uses WCD9375 RX through `MultiMedia2` (`hw:0,1`).
  Earpiece uses the top AW88263S (`0x34`) in the ACF `Receiver` profile (the
  stock sweet overlay disables `wsa_macro`/`wsa881x`); the second built-in mic
  is `AMIC3` -> `ADC2` (MUX `INP3`) -> `TX SWR_ADC0`.

## What was fixed

| Patch | Purpose |
|---|---|
| `patches/linux/0001-asoc-aw88261-aw88263s-and-fixes.patch` | AW88261 driver: match `awinic,aw88263s`, support sample-rate/bit-width changes (PLL), usable TLV volume control, **fix incorrect masks for boost registers** (main cause of sound cutting off after ~0.1 s). |
| `patches/linux/0002-asoc-q6asm-reset-and-wrap.patch` | Q6ASM fixes from upstream: reset `queue_ptr`/`dsp_buf`/`hw_ptr` on prepare and wrap the hw pointer after a full ring. |
| `patches/linux/0003-asoc-sm8250-set-fmt-all-codecs.patch` | Call `set_fmt()` on every codec DAI in a BE link (second AW88263S needs the negotiated I2S format too). |
| `patches/linux/0004-arm64-dts-qcom-sm7150-xiaomi-sweet-audio.patch` | Sweet DTS: wire both `Speaker`/`Speaker2` amps into `speaker_playback_dai`, add ACF `firmware-name`. |
| `patches/linux/0005-arm64-dts-qcom-sm7150-xiaomi-fix-sd-cd-gpio-polarity.patch` | SD card `cd-gpios` polarity fix for sweet (not audio; optional for audio-only installs). |
| `patches/linux/0006-asoc-aw88261-reduce-log-spam.patch` | AW88261: Val Packett v2 `3/7` — PLL/sysst retry messages moved to `dev_dbg`; one aggregated `start failure` error if startup fails. |
| `patches/linux/0007-asoc-aw88261-add-tdm-support.patch` | AW88261: Val Packett v2 `2/7` — TDM slot configuration and `DSP_A`/`DSP_B` formats. |
| `patches/linux/0008-asoc-aw88261-remove-volume-fade.patch` | AW88261: Val Packett v2 `4/7` — remove software volume fade-in/out and its controls. |
| `patches/linux/0009-asoc-aw88261-start-synchronously.patch` | AW88261: Val Packett v2 `5/7` — start the amplifier synchronously instead of via delayed work; verified on legacy q6afe/LPASS. |
| `patches/linux/0010-asoc-q6afe-remove-debug-printks.patch` | Q6AFE: remove leftover debug `printk` calls (`DBG`, clock and SD-line dumps). |
| `patches/linux/0011-remoteproc-qcom-q6v5-report-repeated-handover-once.patch` | `qcom_q6v5`: log the repeated "Handover signaled, but it already happened" message once instead of an interrupt-flood spam (from surya patch 0116). |
| `patches/linux/0012-watchdog-qcom-wdt-stop-boot-enabled-watchdog-on-suspend.patch` | `qcom_wdt`: also stop/restart a boot-enabled watchdog (`WDOG_HW_RUNNING`) across suspend; otherwise the bark IRQ panics and reboots the phone during longer s2idle. |
| `patches/linux/0013-asoc-wcd937x-use-cansleep-for-reset-gpio.patch` | `wcd937x`: use `gpiod_set_value_cansleep()` for the reset GPIO (the LPASS LPI GPIO controller can sleep). |
| `patches/linux/0014-pinctrl-qcom-sm7150-lpass-lpi-fix-swr_tx_data-mux-on-gpio1.patch` | `pinctrl-sm7150-lpass-lpi`: select `swr_tx_data` on `gpio1` in the hardware function slot (without it SoundWire TX never enumerates). |
| `patches/linux/0015-arm64-dts-qcom-sm7150-add-lpass-macros-and-soundwire.patch` | `sm7150.dtsi`: add `lpass-va/tx/rx-macro` and `swr1`/`swr2` controllers (correct clocks, no `dcodec` vote, PDC wake IRQ). |
| `patches/linux/0016-arm64-dts-qcom-sm7150-fix-wcd9375-reset-pinctrl.patch` | `sm7150.dtsi`: mux the WCD9375 reset pin as GPIO instead of `cdc_pdm_rx` and stop forcing its level. |
| `patches/linux/0017-arm64-dts-qcom-sm7150-xiaomi-common-pin-wcd9375-rails-to-1.8V.patch` | `sm7150-xiaomi-common.dtsi`: pin L10A/L15A to 1.8 V (WCD9375 `vdd-px`/`vdd-rxtx`/`vdd-buck`). |
| `patches/linux/0018-arm64-dts-qcom-sm7150-xiaomi-sweet-wire-up-wcd9375-microphone.patch` | Sweet DTS: add WCD9375/SoundWire nodes, `MultiMedia2` + `WCD Capture` DAI link, mic routing, TX port mapping `<2 2 3 4>`. |
| `patches/linux/0019-arm64-dts-qcom-sm7150-xiaomi-sweet-add-wcd9375-headphone-playback.patch` | Sweet DTS: add `WCD Playback` BE (`RX_CODEC_DMA_RX_0` → `wcd9375 0`/`swr1`/`lpass_rx_macro`), `MultiMedia2` playback + `MultiMedia3` capture, HP audio-routing. |
| `patches/linux/0020-pinctrl-qcom-sm7150-lpass-lpi-fix-swr_rx_data-mux-on-gpio5.patch` | `pinctrl-sm7150-lpass-lpi`: select `swr_rx_data` on `gpio5` in the correct function slot (without it RX SoundWire reads fail with `-EIO`). |
| `patches/linux/0021-asoc-qcom-q6dsp-clocks-guard-against-missing-drvdata-on-adsp-recovery.patch` | `q6dsp-lpass-clocks`: guard `clk_q6dsp_prepare`/`unprepare` against missing drvdata to prevent a kernel oops during ADSP recovery/re-registration. |
| `patches/linux/0022-arm64-dts-qcom-sm7150-xiaomi-sweet-route-headset-mic-adc2-via-tx-swr-adc0.patch` | Sweet DTS: route WCD9375 `ADC2_OUTPUT` to `TX SWR_ADC0` (shared with ADC1); required for AMIC2/headset mic capture on this hardware. |

Userspace files:

- `ucm/Xiaomi/sweet/HiFi.conf` and `ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf` —
  ALSA UCM2 configuration for the `Redmi Note 10 Pro` sound card (2-channel
  stereo speaker, WCD9375 `Headphones` with jack detection/auto-switch, WCD9375
  `Mic` on `MultiMedia3`; fixed amplifier volume 340 = −5 dB).
- `firmware/acf/aw882xx_pid_2032_acf.txt` — decoded AW88263S ACF register table
  (provenance and legal notes in `firmware/README.md`); `scripts/mk-acf.py`
  builds the binary from it.
- `suspend/91-bt-uart-no-wakeup.rules`, `suspend/92-sdw-no-pm.rules` and
  `suspend/50-adsp-sensorspd.sh` — suspend/resume and SoundWire runtime-PM fixes
  for SM7150/sweet (disable Bluetooth UART wake, keep SoundWire controllers active
  after resume bug, rearm `hexagonrpcd-adsp-sensorspd` after resume).
- `scripts/setup-hexagonrpcd.sh` + `packaging/hexagonrpcd/` — builds a patched
  `hexagonrpcd` with writable sensor-registry support, mounts the `persist`
  partition at `/mnt/vendor/persist` and installs the service drop-ins required
  for stable WCD9375/SoundWire operation.
- `scripts/test-microphone.sh` — speaker-to-mic loopback check via PipeWire.
- `scripts/test-top-mic.sh` — direct ALSA loopback check for the top microphone (AMIC3/ADC2).
- PipeWire/WirePlumber is used as the audio server; PulseAudio backend must be
  replaced by `postmarketos-base-ui-audio-backend-pipewire` (see below).

## Repository layout

```
.
├── AGENTS.md                  # working notes / development log
├── Makefile                   # helpers: patch checks, packaging checks
├── patches/linux/             # patches against sm7150-mainline/linux v7.1_rc3
├── ucm/                       # ALSA UCM2 files for sweet
├── suspend/                   # udev rule and system-sleep hook for suspend/resume
├── packaging/                 # pmaports overlay, add-on APKBUILD, upstream notes
├── firmware/                  # decoded ACF register table (acf/) + README/LICENSE
├── scripts/                   # build/install/test helpers (run on phone)
├── docs/                      # hardware notes, resources/links, working plan
└── artifacts/                 # local-only downloads/extracted files (gitignored)
```

Documentation languages: English (`README.md`, `docs/*.md`, `firmware/README.md`)
and Russian (`README.ru.md`, `docs/*.ru.md`, `firmware/README.ru.md`, `packaging/README.ru.md`).

## Installation

### Option A — packaged installation (pmaports overlay)

For distribution to other users, use the overlay in `packaging/pmaports/`:

- patched kernel package `linux-postmarketos-qcom-sm7150`;
- add-on package `xiaomi-sweet-audio` with UCM files; the package builds the
  AW88263S ACF firmware from `firmware/acf/aw882xx_pid_2032_acf.txt` and
  installs it.

See `packaging/README.md` (or `packaging/README.ru.md`) for the pmaports
integration, build and deploy steps. No stock blob has to be extracted.

### Option B — manual installation (existing postmarketOS install)

Assumes a working postmarketOS installation on `xiaomi-sweet` with kernel
`7.1.0-rc3-sm7150` (sm7150-mainline `linux` tag `v7.1_rc3`).

#### 1. Switch the audio backend to PipeWire

```sh
sudo apk del postmarketos-base-ui-audio-backend-pulseaudio
sudo apk add postmarketos-base-ui-audio-backend-pipewire
# remove PulseAudio's WirePlumber override if still present after package removal
sudo rm -f /usr/share/wireplumber/wireplumber.conf.d/51-pulseaudio.conf
```

#### 2. Apply kernel patches and build audio modules

The patches are against `https://github.com/sm7150-mainline/linux` tag `v7.1_rc3`.

```sh
git clone --depth 1 --branch v7.1_rc3 https://github.com/sm7150-mainline/linux.git linux-v7.1_rc3
KERNEL_SRC=$PWD/linux-v7.1_rc3 make check-patches
KERNEL_SRC=$PWD/linux-v7.1_rc3 make apply-patches
```

A reference build workflow (as used on the device itself, `/home/user/kbuild`):

```sh
# on the phone, inside the patched kernel tree:
cp /boot/config .config
make LLVM=1 ARCH=arm64 olddefconfig
KDIR=/home/user/kbuild ./scripts/build-modules.sh
KERNEL_RELEASE=7.1.0-rc3-sm7150 sudo ./scripts/install-modules.sh
```

`scripts/build-modules.sh` builds the AW88263S/WCD9375/SoundWire/LPASS-macro/
q6asm/q6afe/sm8250/remoteproc/watchdog modules, `dtbs` and `vmlinuz.efi` (the
pinctrl fix `0014` is built-in; set `BUILD_KERNEL=0` to skip the kernel during
module iteration). `scripts/install-modules.sh` backs up original modules, kernel
and DTB to `/home/user/kbackup/repo-install/` and installs the new ones.

#### 3. Install UCM configuration, ACF firmware and stability fixes

`install-configs.sh` generates the AW88263S ACF binary from the tracked register
table (`firmware/acf/aw882xx_pid_2032_acf.txt`) with `scripts/mk-acf.py` and
installs it together with the UCM files (Speaker + Mic) and the suspend/resume
fixes:

```sh
sudo ./scripts/install-configs.sh
```

Then install the patched `hexagonrpcd` and `persist` mount (requires `meson`,
`samurai`/`ninja`, `clang`, `linux-headers`; the script can download the source
tarball of commit `9f987970f9`):

```sh
sudo ./scripts/setup-hexagonrpcd.sh
```

Optional: to verify the generated binary against a stock blob from your own ROM
or to install an externally supplied file, see `firmware/README.md` and use
`ARTIFACTS_FW=/path/to/aw882xx_pid_2032_acf.bin sudo ./scripts/install-configs.sh`.

This installs:

- `/usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf`
- `/usr/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`
- `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
- `/usr/lib/firmware/aw88261_acf.bin` (fallback filename)
- `/etc/udev/rules.d/91-bt-uart-no-wakeup.rules`
- `/usr/lib/systemd/system-sleep/50-adsp-sensorspd.sh`

#### 4. Reboot and test

```sh
sudo reboot
```

After logging in:

```sh
./scripts/test-four-tone.sh
```

Standard check (do **not** stop PipeWire services during it):

1. ALSA — 440 Hz via `aplay -D hw:0,0`
2. ALSA — 880 Hz via `aplay -D hw:0,0`
3. PipeWire-Pulse — 880 Hz via `paplay`
4. PipeWire-Pulse — 440 Hz via `paplay`

Tones are 2 s long at a very quiet level (amplitude 0.01, amplifier volume 340,
sink volume 70%). Expected result: all four tones play at full length without
cut-offs. The script detects the user owning the active graphical session and
waits until WirePlumber releases the PCM device before the direct ALSA tones.

Microphone check:

```sh
./scripts/test-microphone.sh
```

It plays a 440 Hz tone through the speaker for 2 s and records it through the
PipeWire `Built-in Microphone` source (UCM `Mic` device), verifying the 440 Hz
component; a successful run ends with `Microphone check OK`. The top microphone
(AMIC3/ADC2) has its own loopback check:

```sh
./scripts/test-top-mic.sh
```

## Known issues / notes

- **LPASS boot race (diagnosed):** 10/10 test boots created the sound card. The
  `deferred probe pending: ... Failed to get clk 'core'` and
  `MultiMedia1: error getting cpu dai name` messages are benign `-EPROBE_DEFER`
  reasons while waiting for `q6afecc`/`q6asmdai`. Two older failures (out of ~25
  recorded boots) had ADSP never publishing the audio PD/`apr_audio_svc`; a
  reboot recovers.
- **ADSP `sensor_process` crash after boot (fixed via hexagonrpcd workaround):**
  stock pmOS `hexagonrpcd` 0.4.0 exposes a read-only sensor registry, so the ADSP
  `sensor_process` watchdog fires ~53 s after boot (`USER-PD DOG detects stalled
  initialization`). Without WCD9375 this only reset the ADSP, but with SoundWire
  active the card then fails to re-instantiate (`IRQ sync failed to resume: -16`,
  `failed to instantiate card -16`) until reboot; if playback is active during
  recovery, patch `0021` avoids a `clk_q6dsp_prepare` NULL-deref oops/hang.
  `scripts/setup-hexagonrpcd.sh` installs a patched daemon with writable `-P`
  registry, mounts `persist` and adds the `-R`/`-P` service drop-ins. The
  intermittent `sensor_process` init stall was a race between the two FastRPC
  `INIT_ATTACH*` calls: sensorspd must attach after rootpd (`After=` plus a 1 s
  `ExecStartPre` pause), which fixed 10/10 test boots. Check `/proc/asound/cards`
  after >60 s uptime.
- **SoundWire runtime PM:** `qcom-soundwire` command reads fail after runtime
  autosuspend on this controller (3 s), breaking `snd_soc_link_prepare` with
  `-EIO`/`read underflow`. The udev rule `suspend/92-sdw-no-pm.rules` keeps both
  controllers at `power/control=on`; a proper fix should restore the command FIFO
  state in `swrm_runtime_resume`.
- **Log spam:** PLL retry spam is suppressed by patch `0006`; only an aggregated
  `start failure (-N)` is logged if the unrouted startup playback attempt cannot
  lock. Repeated handover interrupts are logged once (patch `0011`).
- **Suspend wake:** with the shipped udev rule Bluetooth can no longer wake the
  phone from suspend (incoming calls still wake it through the modem). The
  `qcom_wdt` patch `0012` prevents watchdog reboots during longer suspends.
- **Volume:** `Speaker`/`Speaker2 PCM Playback Volume` 0 mutes the corresponding
  amplifier; UCM fixes both at 340 (−5 dB). PipeWire controls loudness in
  software (`pactl set-sink-volume`; 50% = −18 dB). Keep 340 for stable playback.
- Changes under `/usr/lib/modules/...`, `/boot/dtbs/...`, `/usr/share/alsa/ucm2/...`
  and `/usr/lib/firmware/...` are not tracked by `apk`; package updates may
  overwrite manual installs. Prefer the pmaports overlay for a persistent setup.
- `aw882xx_pid_2032_acf.bin` is not stored in this repository: it is generated at
  install/build time from the tracked `firmware/acf/aw882xx_pid_2032_acf.txt`
  register table with `scripts/mk-acf.py`, producing the 1304-byte binary
  byte-for-byte. Do not commit or redistribute the stock vendor blob either.

## Packaging and distribution

- `packaging/pmaports/` — overlay for pmaports: patched
  `linux-postmarketos-qcom-sm7150` and add-on `xiaomi-sweet-audio` package.
- `packaging/upstream/` — files and notes for submitting the patches to
  `sm7150-mainline/linux`, `sm7150-mainline/alsa-ucm-conf`, upstream
  `alsa-ucm-conf`, and optionally `firmware-xiaomi-sweet`.
- `make check-acf` rebuilds the ACF binary from the text table (and compares it
  with a local stock blob if present); `make check-packaging` verifies that
  packaging copies stay in sync with `patches/linux/`, `ucm/` and `firmware/acf/`.

## Remaining audio backlog

- [x] Verify stereo on both speakers (top/bottom, L/R channel mapping)
- [x] Replace the proprietary ACF blob with a decoded open register table + generator
- [x] Headphones (3.5 mm) playback + jack detection (WCD9375/SoundWire)
- [x] Earpiece/receiver (top AW88263S Receiver profile via UCM `Earpiece`)
- [x] Built-in microphone capture (AMIC1/ADC1/WCD9375/SoundWire)
- [x] Headset microphone (TRRS AMIC2/ADC2; UCM `Headset Mic`, auto-switch by `Mic Jack`)
- [x] Top/upper microphone (AMIC3/ADC2 MUX INP3; UCM `Top Mic`; sweet has no DMIC)
- [ ] Voice-call audio (modem + ADSP; currently not working in mainline)
- [ ] Volume/mute integration via UCM/PipeWire (hardware keys, remembered state)
- [x] Suspend/resume stability: 5/5 real s2idle cycles with audio test after resume
- [ ] Bluetooth audio regression check (A2DP/HFP)
- [ ] Upstream submission of DTS/driver/UCM patches

## License

- `patches/linux/` — **GPL-2.0-only** (derived from the Linux kernel, see root `LICENSE`;
  patches by upstream authors retain their original copyright/attribution).
- `ucm/` — **BSD-3-Clause** (see `ucm/LICENSE`).
- `packaging/`, `scripts/`, `docs/`, `Makefile`, `README.md`, `README.ru.md`,
  `AGENTS.md` — **MIT** (see `LICENSE-MIT`).
- `firmware/acf/` and `firmware/README*.md` — **MIT** (decoded ACF register table and
  docs); the original vendor AW88263S ACF binary is proprietary, is not stored in
  this repository, and is not licensed under the project licenses (see
  `firmware/LICENSE` and `firmware/README.md`).

## Acknowledgements

The ACF container format was independently implemented based on publicly
available format definitions and structures documented in the Linux kernel
Awinic AW88395 driver.

Relevant upstream references:

- `sound/soc/codecs/aw88395/aw88395_lib.c`
- `sound/soc/codecs/aw88395/aw88395_lib.h`
- `sound/soc/codecs/aw88395/aw88395_data_type.h`

The referenced Linux kernel driver is distributed under GPL-2.0-only. This
project does not copy or redistribute the driver's source code. The Python
generator `scripts/mk-acf.py` is an independent implementation using only the
Python standard library.

## References / credits

- `sm7150-mainline/linux` (v7.1_rc3) and `sm7150-mainline/alsa-ucm-conf`
- Val Packett, upstream patch series "ASoC: codecs: aw88261: fixes and cleanup" (v2 1/7–7/7)
- `woodyst/surya-pmos` — SM7150 audio bring-up, patch 0005 (`sm8250: call set_fmt on every
  codec DAI`), patch 0116 (log repeated handover once), suspend/udev/power notes
- `m0s4ik/thinksmart-view-debian` — Q6ASM reset/wrap patches
- Stock MIUI V14.0.8.0.TKFMIXM vendor image for hardware layout and the original ACF register values
- See `docs/hardware.md` and `docs/resources.md` for details and download links.
