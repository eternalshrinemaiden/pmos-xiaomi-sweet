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
- Not yet implemented: headphones (3.5 mm / WCD9375), built-in microphones,
  headset mic, earpiece/receiver, voice-call audio, suspend/resume stability.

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
- WCD9375 codec is present in the stock board DTS (for headphones/microphones)
  but not yet wired in the mainline sweet DTS. Stock `handset` routing uses
  `wsa_macro`/`wsa881x` over SoundWire, so the earpiece is likely a separate
  WSA881x amplifier.

## What was fixed

| Patch | Purpose |
|---|---|
| `patches/linux/0001-asoc-aw88261-aw88263s-and-fixes.patch` | AW88261 driver: match `awinic,aw88263s`, support sample-rate/bit-width changes (PLL), usable TLV volume control, **fix incorrect masks for boost registers** (main cause of sound cutting off after ~0.1 s). |
| `patches/linux/0002-asoc-q6asm-reset-and-wrap.patch` | Q6ASM fixes from upstream: reset `queue_ptr`/`dsp_buf`/`hw_ptr` on prepare and wrap the hw pointer after a full ring. |
| `patches/linux/0003-asoc-sm8250-set-fmt-all-codecs.patch` | Call `set_fmt()` on every codec DAI in a BE link (second AW88263S needs the negotiated I2S format too). |
| `patches/linux/0004-arm64-dts-qcom-sm7150-xiaomi-sweet-audio.patch` | Sweet DTS: wire both `Speaker`/`Speaker2` amps into `speaker_playback_dai`, add ACF `firmware-name`. |
| `patches/linux/0005-arm64-dts-qcom-sm7150-xiaomi-fix-sd-cd-gpio-polarity.patch` | SD card `cd-gpios` polarity fix for sweet (not audio; optional for audio-only installs). |

Userspace files:

- `ucm/Xiaomi/sweet/HiFi.conf` and `ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf` —
  ALSA UCM2 configuration for the `Redmi Note 10 Pro` sound card (2-channel
  stereo route, fixed amplifier volume 340 = −5 dB).
- `firmware/acf/aw882xx_pid_2032_acf.txt` — decoded AW88263S ACF register table
  (provenance and legal notes in `firmware/README.md`); `scripts/mk-acf.py`
  builds the binary from it.
- PipeWire/WirePlumber is used as the audio server; PulseAudio backend must be
  replaced by `postmarketos-base-ui-audio-backend-pipewire` (see below).

## Repository layout

```
.
├── AGENTS.md                  # working notes / development log
├── Makefile                   # helpers: patch checks, packaging checks
├── patches/linux/             # patches against sm7150-mainline/linux v7.1_rc3
├── ucm/                       # ALSA UCM2 files for sweet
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

`scripts/build-modules.sh` builds `snd-soc-aw88261.ko`, `q6asm.ko`,
`q6asm-dai.ko`, `snd-soc-sm8250.ko` and `dtbs`; `scripts/install-modules.sh`
backs up original modules and DTB to `/home/user/kbackup/repo-install/` and
installs the new ones.

#### 3. Install UCM configuration and ACF firmware

`install-configs.sh` generates the AW88263S ACF binary from the tracked register
table (`firmware/acf/aw882xx_pid_2032_acf.txt`) with `scripts/mk-acf.py` and
installs it together with the UCM files:

```sh
sudo ./scripts/install-configs.sh
```

Optional: to verify the generated binary against a stock blob from your own ROM
or to install an externally supplied file, see `firmware/README.md` and use
`ARTIFACTS_FW=/path/to/aw882xx_pid_2032_acf.bin sudo ./scripts/install-configs.sh`.

This installs:

- `/usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf`
- `/usr/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`
- `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
- `/usr/lib/firmware/aw88261_acf.bin` (fallback filename)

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

Tones are 2 s long at a quiet level (amplitude 0.08, amplifier volume 340,
sink volume 70%). Expected result: all four tones play at full length without
cut-offs. If you need direct ALSA, wait ~6 s after playback so WirePlumber
suspends the idle sink and releases the PCM device.

## Known issues / notes

- **LPASS boot race:** occasionally the sound card is not created on boot
  (`qcom-sm7150-lpass-lpi-pinctrl: Failed to get clk 'core'` or
  `MultiMedia1: error getting cpu dai name`). A reboot usually fixes it; see
  surya patch `0032 drop unimplemented LPASS dcodec` as a possible permanent
  workaround.
- **Noisy PLL retries** in dmesg before I2S clock appears; harmless for playback.
- **Volume:** `Speaker`/`Speaker2 PCM Playback Volume` 0 mutes the corresponding
  amplifier; UCM fixes both at 340 (−5 dB). PipeWire controls loudness in
  software (`pactl set-sink-volume`; 50% = −18 dB). Keep 340 for stable playback.
- Changes under `/usr/lib/modules/...`, `/boot/dtbs/...`, `/usr/share/alsa/ucm2/...`
  and `/usr/lib/firmware/...` are not tracked by `apk`; package updates may
  overwrite manual installs. Prefer the pmaports overlay for a persistent setup.
- `aw882xx_pid_2032_acf.bin` is a proprietary vendor binary; it is gitignored and
  not stored in this repository. The tracked `firmware/acf/aw882xx_pid_2032_acf.txt`
  is a decoded transcription of its register values and `scripts/mk-acf.py`
  regenerates the 1304-byte binary locally; do not commit or redistribute the
  stock blob itself.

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
- [ ] Headphones (3.5 mm) playback + jack detection (WCD9375/SoundWire)
- [ ] Earpiece/receiver and speakerphone routing (likely WSA881x + WCD9375)
- [ ] Built-in microphones capture (WCD9375/DMIC)
- [ ] Headset microphone
- [ ] Voice-call audio (modem + ADSP; currently not working in mainline)
- [ ] Volume/mute integration via UCM/PipeWire (hardware keys, remembered state)
- [ ] Suspend/resume stability without ADSP crashes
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
  codec DAI`), UCM/50-series references
- `m0s4ik/thinksmart-view-debian` — Q6ASM reset/wrap patches
- Stock MIUI V14.0.8.0.TKFMIXM vendor image for hardware layout and the original ACF register values
- See `docs/hardware.md` and `docs/resources.md` for details and download links.
