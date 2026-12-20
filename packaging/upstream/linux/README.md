# Upstream Linux submission notes

English | [Русский](README.ru.md)

The patches in `patches/linux/` apply to `sm7150-mainline/linux` tag `v7.1_rc3`
(`https://github.com/sm7150-mainline/linux`). For upstream Linux and
`sm7150-mainline`, they should be split/sent as separate commits where needed.

| Patch | What it changes | Upstream source / suggested action |
|---|---|---|
| `0001-asoc-aw88261-aw88263s-and-fixes.patch` | `aw88261`: match `awinic,aw88263s`; PLL/sample-rate/bit-width support; usable TLV volume; fix boost-register masks | Composite of Val Packett v2 series `1/7` (`support changing sample rate and bit width`), `6/7` (`fix incorrect masks for boost regs`), `7/7` (`make volume control usable`) plus the `awinic,aw88263s` OF/I2C ID. For ASoC upstream, split these into separate commits and include the aw88263s ID in its own commit. |
| `0002-asoc-q6asm-reset-and-wrap.patch` | `q6asm`: reset PCM positions on prepare; wrap `hw_ptr` after a full ring | Already in upstream as commits `54e89fab723d` and `222d04cf55bc`; keep both fixes together when rebasing. |
| `0003-asoc-sm8250-set-fmt-all-codecs.patch` | `sm8250`: call `set_fmt()` on every codec DAI in a BE link | Ported from `woodyst/surya-pmos` patch `0005`; send to ASoC (`sound/soc/qcom/sm8250.c`) and `sm7150-mainline`. |
| `0004-arm64-dts-qcom-sm7150-xiaomi-sweet-audio.patch` | sweet DTS: wire `Speaker` and `Speaker2` AW88263S into `speaker_playback_dai`, add ACF `firmware-name` | Send to `sm7150-mainline/linux` first (depends on the driver patches and on the ACF firmware path). |
| `0005-arm64-dts-qcom-sm7150-xiaomi-fix-sd-cd-gpio-polarity.patch` | SD card `cd-gpios` polarity fix for sweet | Separate from audio; submit to `sm7150-mainline/linux` as its own DTS fix. |

## Notes for upstream ASoC review

- The `aw88261` compatible `awinic,aw88263s` is needed because sweet uses two
  AW88263S amplifiers connected to the same `PRIMARY_MI2S_RX` data line.
- The boost-register mask fix (`~` masks in `aw88261_reg_force_set()`) is
  independent of the sample-rate/volume changes and should be the first commit
  in the series, because it fixes the ~0.1 s playback cut-off.
- Keep patch `0004` DTS separate from driver changes; mention the ACF
  `firmware-name` path (`qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`) and
  the fallback `/usr/lib/firmware/aw88261_acf.bin` (the container is generated
  from the open register table in this repository).
- Verify with `make check-patches KERNEL_SRC=/path/to/clean/linux-v7.1_rc3`
  before sending the series.
