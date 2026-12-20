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
  - WCD937x codec node is present in the stock overlay (headphones/microphones not brought
    up in mainline sweet DTS yet).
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

## Debug notes

- Amplifier registers via debugfs: `sudo mount -t debugfs none /sys/kernel/debug` then
  `sudo cat /sys/kernel/debug/regmap/4-0034/registers`.
  - During playback: `0x04 SYSCTRL = 0x3440` (enabled/unmuted), `0x02 SYSST = 0x0111`
    (PLL/clock OK), `0x05 SYSCTRL2 = 0x044c` at volume 330.
  - `0x00 = 0x2032` (AW88263S chip ID).
- Volume control: `amixer -c 0 cset name='Speaker PCM Playback Volume' 340` and same for
  `Speaker2` (0 = −90 dB mute, 360 = 0 dB). UCM sets 340 and flips the level to the
  software PipeWire sink volume. At 250 the level was too quiet/unstable in tests;
  keep 340.
- Standard 4-tone test: see `scripts/test-four-tone.sh` (amplitude 0.08, amp volume
  340, sink 70%); do not stop PipeWire/pipewire-pulse/wireplumber services during
  testing, otherwise the desktop volume control can disappear until re-login.
- The critical cut-off bug was in `aw88261_reg_force_set()`: masks for BSTCTRL registers
  were passed without `~` to `regmap_update_bits()`, clearing/overwriting unrelated bits.
  Applying upstream patch 6/7 (`fix incorrect masks for boost regs`) restored full-length
  playback.
