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
| `0006-asoc-aw88261-reduce-log-spam.patch` | `aw88261`: PLL/sysst retry logs at `dev_dbg`, one `start failure` error | Val Packett v2 `3/7` (`remove spammy error messages`); fold into the main ASoC aw88261 series. |
| `0007-asoc-aw88261-add-tdm-support.patch` | `aw88261`: TDM slot config, `DSP_A`/`DSP_B` format | Val Packett v2 `2/7` (`support TDM`); fold into the ASoC aw88261 series. |
| `0008-asoc-aw88261-remove-volume-fade.patch` | `aw88261`: remove software volume fade-in/out controls | Val Packett v2 `4/7`; fold into the ASoC aw88261 series. |
| `0009-asoc-aw88261-start-synchronously.patch` | `aw88261`: remove delayed work and start PA synchronously | Val Packett v2 `5/7`; verified on legacy q6afe/LPASS, include in the same series. |
| `0010-asoc-q6afe-remove-debug-printks.patch` | `q6afe`: drop leftover debug `printk` calls | Local cleanup for the `sm7150-mainline` tree (printks are present in tag `v7.1_rc3`); submit as a small `sm7150-mainline` patch. |
| `0011-remoteproc-qcom-q6v5-report-repeated-handover-once.patch` | `qcom_q6v5`: report a repeated handover only once (`dev_err_once`) | From `woodyst/surya-pmos` patch `0116`; submit to remoteproc (`drivers/remoteproc/qcom_q6v5.c`). |
| `0012-watchdog-qcom-wdt-stop-boot-enabled-watchdog-on-suspend.patch` | `qcom_wdt`: stop/restart boot-enabled watchdog across suspend | Submit to Linux watchdog (`drivers/watchdog/qcom-wdt.c`). Without it a `WDOG_HW_RUNNING` watchdog is not stopped on s2idle and its bark IRQ panics/reboots the phone. |
| `0013-asoc-wcd937x-use-cansleep-for-reset-gpio.patch` | `wcd937x`: use `gpiod_set_value_cansleep()` for reset GPIO | Local fix for sm7150 LPASS LPI GPIO (can sleep); submit to ASoC WCD937x maintainers. |
| `0014-pinctrl-qcom-sm7150-lpass-lpi-fix-swr_tx_data-mux-on-gpio1.patch` | `pinctrl-sm7150-lpass-lpi`: put `swr_tx_data` in the correct function slot on `gpio1` | Generic pinctrl fix for `sm7150-lpass-lpi`; submit to `sm7150-mainline` / Linux pinctrl. |
| `0015-arm64-dts-qcom-sm7150-add-lpass-macros-and-soundwire.patch` | `sm7150.dtsi`: LPASS VA/TX/RX macro + `swr1`/`swr2` nodes (no `dcodec`, PDC wake IRQ) | Submit to `sm7150-mainline/linux` as a prerequisite for WCD9375 boards. |
| `0016-arm64-dts-qcom-sm7150-fix-wcd9375-reset-pinctrl.patch` | `sm7150.dtsi`: WCD9375 reset pin as GPIO (not `cdc_pdm_rx`), no forced level | Fold into the sm7150 WCD937x DTS series. |
| `0017-arm64-dts-qcom-sm7150-xiaomi-common-pin-wcd9375-rails-to-1.8V.patch` | `sm7150-xiaomi-common.dtsi`: pin L10A/L15A rails to 1.8 V | Fold into the sm7150-xiaomi-common DTS series. |
| `0018-arm64-dts-qcom-sm7150-xiaomi-sweet-wire-up-wcd9375-microphone.patch` | sweet DTS: WCD9375/SoundWire, `MultiMedia2` + `WCD Capture` BE, mic routing, TX port mapping | Board-specific; submit to `sm7150-mainline/linux` after the SoC DTS and driver patches. |
| `0019-arm64-dts-qcom-sm7150-xiaomi-sweet-add-wcd9375-headphone-playback.patch` | sweet DTS: `WCD Playback` BE (`RX_CODEC_DMA_RX_0` → `wcd9375 0`/`swr1`/`lpass_rx_macro`), MM2 playback + MM3 capture, HP routing | Board-specific; submit with the WCD9375 series. |
| `0020-pinctrl-qcom-sm7150-lpass-lpi-fix-swr_rx_data-mux-on-gpio5.patch` | `pinctrl-sm7150-lpass-lpi`: put `swr_rx_data` in the correct function slot on `gpio5` | Generic pinctrl fix; submit with patch 0014. |
| `0021-asoc-qcom-q6dsp-clocks-guard-against-missing-drvdata-on-adsp-recovery.patch` | `q6dsp-lpass-clocks`: guard prepare/unprepare/vote against missing drvdata | Local hardening for ADSP crash recovery; submit to ASoC QCOM. |
| `0022-arm64-dts-qcom-sm7150-xiaomi-sweet-route-headset-mic-adc2-via-tx-swr-adc0.patch` | sweet DTS: route `ADC2_OUTPUT` to `TX SWR_ADC0` for AMIC2/headset mic | Board quirk; submit with the WCD9375 DTS series (mainline expected `TX SWR_ADC1` but sweet routes ADC2 to `TX SWR_ADC0`). |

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
- Patches `0006`–`0009` are the remaining upstream Val Packett v2 patches
  (`2/7`–`5/7`); the complete aw88261 set is `0001` + `0006`–`0009`.
- `0012` (`qcom_wdt` suspend) is a generic bug: `qcom_wdt_suspend()` only stops
  the watchdog when `watchdog_active()` is set, but a watchdog enabled by the
  bootloader is kept alive via `WDOG_HW_RUNNING` without `WDOG_ACTIVE`; during
  suspend its core hrtimer cannot feed it, so the bark/pretimeout fires.
- Verify with `make check-patches KERNEL_SRC=/path/to/clean/linux-v7.1_rc3`
  before sending the series.
