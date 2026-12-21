# Hardware and stock-firmware notes (xiaomi-sweet audio)

English | [Русский](hardware.ru.md)

## Stock MIUI images used

- Fastboot ROM: `sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz`
  (Android 13, MIUI 14 Global, MD5 `86d031c6926ef5ae5296ef2e412c0156`, ~7.1 GB).
- Extracted locally under `artifacts/stock/miui/` and `artifacts/work/` (gitignored).

## Where the audio data came from

- Stock DTBO (`images/dtbo.img`) contains the sweet overlay:
  `dtbo_19_00000000.dts` (in `artifacts/work/stock-dts/`).
  - Fragment 8: `dai_mi2s0` (`qcom,msm-mi2s-rx-lines = <1>`, `tx-lines = <2>`), pinctrl
    `gpio49/50/51/52` (`pri_mi2s_*`).
  - Fragment 10: two `awinic,aw88263s` smart PAs on `i2c4` (`0x34` top speaker, `0x35`
    bottom speaker).
  - WCD937x codec node is present in the stock overlay; mainline sweet DTS now
    wires WCD9375 over SoundWire (see below). The stock sweet overlay disables
    `wsa_macro`/`wsa881x` (`qcom,wsa-max-devs = <0>`), and
    `mixer_paths_overlay_static.xml` routes `handset` to the top AW88263S
    (`aw_dev_0_prof = Receiver`).
- Vendor audio configs extracted from `vendor.img` (in `artifacts/work/vendor-audio/`):
  - `etc/mixer_paths_wcd9375.xml`, `etc/mixer_paths_overlay_static.xml`
  - `etc/audio_platform_info.xml`, `etc/acdbdata/`
  - `lib/modules/audio_aw882xx.ko`, `audio_wcd937x.ko`, `audio_machine_talos.ko`
  - `lib64/hw/audio.primary.sm6150.so`
  - `firmware/awinic/aw882xx_pid_2032_acf.bin` (chosen for AW88263S chip ID `0x2032`,
    1304 bytes). The stock blob is kept only locally
    (`artifacts/firmware/aw882xx_pid_2032_acf.bin`, gitignored); its decoded
    register table is tracked in-repo as
    `firmware/acf/aw882xx_pid_2032_acf.txt` and `scripts/mk-acf.py` rebuilds the
    binary byte-for-byte from it. The ACF is a register-only configuration
    container (no executable firmware; the AW88263S has no programmable DSP):
    header metadata plus four register-only sections (Music/Receiver for
    channel 0/1, 45/44 `u16` reg/value pairs), CRC8 per section. See
    `firmware/README.md`.

## Current mainline topology (this repo)

- Sound card: `compatible = "qcom,sm8250-sndcard"`, `model = "Redmi Note 10 Pro"`.
- FE: `MultiMedia1` (`q6asmdai`).
- BE: `speaker_playback_dai`: `PRIMARY_MI2S_RX` → `speaker_amp` (0x34) + `bot_speaker_amp`
  (0x35).
- Verified channel mapping: left channel → top speaker (0x34, `Speaker`),
  right channel → bottom speaker (0x35, `Speaker2`). This matches the stock
  `sound-channel = <0>/<1>` assignment; no DTS swap is needed.
- Amplifier driver: `sound/soc/codecs/aw88261.c` patched for `awinic,aw88263s`, PLL/sample
  rate/bit-width, TLV volume, boost-register masks.
- Firmware name in DTS: `qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`.
- WCD9375/SoundWire capture (Phase 3):
  - `lpass_va_macro`, `lpass_tx_macro`, `lpass_rx_macro` and `swr1`/`swr2`
    (`qcom,soundwire-v1.5.1`) are enabled in DTS; `wcd9375` is reset via
    `&lpass_tlmm 6` (`gpio24` in the stock DT, active low) with L10A/L15A at 1.8 V.
  - TX SoundWire data lane on pin `gpio1` uses function `swr_tx_data`; mainline
    had the wrong function slot, fixed by a built-in pinctrl patch (0014).
  - Capture path: `MultiMedia3` (`hw:0,2`, q6asm DAI TX) → `TX_CODEC_DMA_TX_3`
    (q6afe) → `swr2`/`lpass_tx_macro` → WCD9375 TX (`0x3`) → `ADC1` ← `AMIC1`.
    TX port mapping is `<2 2 3 4>` (patch 0018, from surya 0040).
  - Headphone playback: `MultiMedia2` (`hw:0,1`) → `RX_CODEC_DMA_RX_0` (q6afe) →
    `swr1`/`lpass_rx_macro` → WCD9375 RX (`0x4`) → `HPHL`/`HPHR`; DAPM routes
    `IN1_HPHL ← HPHL_OUT`, `IN2_HPHR ← HPHR_OUT` (patch 0019), RX port mapping
    `<1 2 3 4 5>`. RX SoundWire data1 on `gpio5` also needed the pinctrl function
    slot fix (patch 0020, `swr_rx_data` at func2); without it reads fail with
    `-EIO`/`read underflow`/`DPN_PortCtrl register write failed`.
  - UCM `Headphones`: `RX_HPH PWR Mode LOHIFI`, `RX HPH Mode CLS_H_LOHIFI`,
    `RX_MACRO RX0/1 MUX AIF1_PB`, `RX INT0/1 ...`, `HPHL/HPHR_RDAC Switch`,
    `HPHL/HPHR Volume 20`, `HPHL/HPHR Switch`, `JackControl "Headphone Jack"`,
    `JackHWMute "Speaker"`. Verified: PipeWire auto-selects the Headphones sink,
    440 Hz tone is clean, GNOME volume sounds route to the headphones.
  - Headset microphone (TRRS): `AMIC2 → ADC2 → SoundWire TX` and empirically
    reaches the TX macro on `TX SWR_ADC0` (card route `"TX SWR_ADC0",
    "ADC2_OUTPUT"`, patch `0022`; the mainline-style `ADC2_OUTPUT → TX SWR_ADC1`
    route produced digital silence on sweet). MIC BIAS stays at 1.8 V: setting it
    to 2.75 V like the stock DTB broke MBHC detection (Mic Jack off, impedance
    ramp errors). UCM `Headset Mic` uses `JackControl "Mic Jack"` and
    `ConflictingDevice ["Mic"]`; with a TRRS headset `Headphone Jack=on`,
    `Mic Jack=on`, PipeWire exposes only `HiFi__Headset_Mic__source` and selects
    it as default. Verified with the 440 Hz speaker-to-mic loopback in PipeWire
    (Goertzel ~87).
  - Earpiece: UCM `Earpiece` sets `Speaker Profile Set` to the ACF `Receiver`
    profile on the top AW88263S (`0x34`), sets `Speaker2` (bottom `0x35`) volume
    to 0 and plays `hw:0,0` with volume 240 (~−30 dB). Verified via debugfs:
    top `0x04=0x04c0`, `0x05=0x1140`, bottom `0x05=0x07c0` (mute), and a quiet
    440 Hz loopback. ConflictingDevice with `Speaker`.
  - Top/upper microphone: WCD9375 `AMIC3 -> ADC2` (MUX `INP3`) -> `TX SWR_ADC0`
    -> `TX DEC0` -> `MultiMedia3` (`hw:0,2`). UCM `Top Mic` exposes it as a
    separate PipeWire source; verified with `scripts/test-top-mic.sh` (440 Hz
    speaker loopback). Stock sweet has no DMIC routes; the second built-in mic
    is AMIC3 (used together with AMIC1 in stock `handset-mic`).
  - SoundWire runtime PM workaround: `qcom-soundwire` loses working command reads
    after runtime autosuspend (3 s), so `suspend/92-sdw-no-pm.rules` keeps
    `62ed0000.soundwire`/`62ef0000.soundwire` at `power/control=on`; without it
    playback fails at `snd_soc_link_prepare` with `-EIO`. A proper fix belongs in
    `swrm_runtime_resume`.
  - Verified on sweet: `AMIC1 → ADC1 → SoundWire TX` captures live audio (440 Hz
    speaker-to-mic loopback via `scripts/test-microphone.sh`); `arecord -D hw:0,2`
    and PipeWire `Built-in Microphone` both work. DMIC0/DMIC2 routes are not
    present in the stock sweet routing and returned silence; AMIC2 is the
    headset mic.
  - `hexagonrpcd` needs the patched build + mounted `persist` sensor registry
    (`scripts/setup-hexagonrpcd.sh`). The intermittent ADSP `sensor_process`
    `USER-PD DOG detects stalled initialization` (~53 s after boot) was a race
    between the rootpd and sensorspd FastRPC `INIT_ATTACH*` calls: if sensorspd
    attached first, sensor initialization never requested files. Ordering
    sensorspd after rootpd (`After=hexagonrpcd-adsp-rootpd.service` plus
    `ExecStartPre=/bin/sleep 1`) fixed 10/10 test boots. `clk_q6dsp_prepare` NULL
    guard (patch 0021) prevents a kernel oops/hang if the ADSP still recovers
    during active audio.

## Debug notes

- Amplifier registers via debugfs: `sudo mount -t debugfs none /sys/kernel/debug` then
  `sudo cat /sys/kernel/debug/regmap/4-0034/registers`.
  - During playback: `0x04 SYSCTRL = 0x3440` (enabled/unmuted), `0x02 SYSST = 0x0111`
    (PLL/clock OK), `0x05 SYSCTRL2 = 0x044c` at volume 330.
  - Earpiece (top `Receiver` profile, volume 240): `0x04 = 0x04c0`,
    `0x05 = 0x1140`; bottom muted at volume 0: `0x05 = 0x07c0`.
  - `0x00 = 0x2032` (AW88263S chip ID).
- Volume control: `amixer -c 0 cset name='Speaker PCM Playback Volume' 340` and same for
  `Speaker2` (0 = −90 dB mute, 360 = 0 dB). UCM sets 340 and flips the level to the
  software PipeWire sink volume. At 250 the level was too quiet/unstable in tests;
  keep 340.
- Standard 4-tone test: see `scripts/test-four-tone.sh` (amplitude 0.01, amp volume
  340, sink 70%); do not stop PipeWire/pipewire-pulse/wireplumber services during
  testing, otherwise the desktop volume control can disappear until re-login.
- Microphone check: `scripts/test-microphone.sh` plays a 2 s 440 Hz tone through the
  Speaker sink and records the default PipeWire source, checking the 440 Hz
  Goertzel component. It tests the built-in mic normally and the headset mic when
  a TRRS headset is plugged (`Mic Jack` selects `Headset Microphone`). For manual
  capture use `arecord -D hw:0,2 -f S16_LE -r 48000 -c 1`
  after setting `TX DEC0 MUX=SWR_MIC`, `TX SMIC MUX0=ADC0`, `ADC1_MIXER Switch=1`,
  `ADC1 Switch=1`, `TX_AIF1_CAP Mixer DEC0=1`, `MultiMedia3 Mixer TX_CODEC_DMA_TX_3=1`
  (the UCM `HiFi` verb does this automatically). For the top mic use
  `scripts/test-top-mic.sh` or set `ADC2 MUX=INP3`, `ADC2_MIXER Switch=1`,
  `ADC2 Switch=1` instead of ADC1. Check `ls /sys/bus/soundwire/devices`
  for `sdw:2:0:0217:010a:00:4` (RX) and `sdw:3:0:0217:010a:00:3` (TX). `Headphone Jack`
  CARD control reports plug state and `HPH Type=2` for stereo headphones.
- Headphone playback check: `pw-play --target=alsa_output.platform-sound.HiFi__Headphones__sink`
  (or `aplay -D hw:0,1` with UCM/amixer routes) after setting `HPHL/HPHR Volume 20`;
  keep sink volume low (~20–40%) while testing. If playback fails with `SWR CMD error`/
  `read underflow`, check that the udev rule `92-sdw-no-pm.rules` is installed.
- `hexagonrpcd` workaround: `/mnt/vendor/persist` must be mounted from
  `/dev/disk/by-partlabel/persist`, the patched daemon must support `-P`, and both
  `hexagonrpcd-adsp-rootpd`/`hexagonrpcd-adsp-sensorspd` drop-ins pass
  `-R /usr/share/qcom/sm7150/Xiaomi/sweet -P /mnt/vendor/persist/sensors/registry/`
  with write permissions on `persist/sensors`. The sensorspd drop-in also needs
  `wait-rootpd.conf` (`After=hexagonrpcd-adsp-rootpd.service`,
  `ExecStartPre=/bin/sleep 1`) to avoid the attach race.
  `scripts/setup-hexagonrpcd.sh` does all of it; verify no
  `sensor_process`/`ASoC error (-16)` in `dmesg` and that `/proc/asound/cards`
  still lists the card after >100 s uptime.
- The critical cut-off bug was in `aw88261_reg_force_set()`: masks for BSTCTRL registers
  were passed without `~` to `regmap_update_bits()`, clearing/overwriting unrelated bits.
  Applying upstream patch 6/7 (`fix incorrect masks for boost regs`) restored full-length
  playback.
