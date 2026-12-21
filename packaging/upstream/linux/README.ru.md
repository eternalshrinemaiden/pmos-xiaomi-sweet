# Заметки для отправки патчей ядра в upstream

[English](README.md) | Русский

Патчи из `patches/linux/` применяются к `sm7150-mainline/linux` тега `v7.1_rc3`
(`https://github.com/sm7150-mainline/linux`). Для upstream Linux и
`sm7150-mainline` их при необходимости стоит разбить/отправлять отдельными
коммитами.

| Патч | Что меняет | Источник / что делать для upstream |
|---|---|---|
| `0001-asoc-aw88261-aw88263s-and-fixes.patch` | `aw88261`: матчинг `awinic,aw88263s`; поддержка PLL/частоты/разрядности; рабочая TLV-громкость; исправление масок boost-регистров | Сборный из серии Val Packett v2: `1/7` (`support changing sample rate and bit width`), `6/7` (`fix incorrect masks for boost regs`), `7/7` (`make volume control usable`) плюс OF/I2C ID `awinic,aw88263s`. Для ASoC upstream разбейте на отдельные коммиты, ID `aw88263s` — отдельным коммитом. |
| `0002-asoc-q6asm-reset-and-wrap.patch` | `q6asm`: сброс позиций PCM при prepare; wrap `hw_ptr` после полного круга | Уже есть в upstream коммитами `54e89fab723d` и `222d04cf55bc`; при ребейзе сохраняйте оба исправления. |
| `0003-asoc-sm8250-set-fmt-all-codecs.patch` | `sm8250`: вызов `set_fmt()` для всех codec DAI в BE-линке | Перенесено из `woodyst/surya-pmos` патча `0005`; отправить в ASoC (`sound/soc/qcom/sm8250.c`) и `sm7150-mainline`. |
| `0004-arm64-dts-qcom-sm7150-xiaomi-sweet-audio.patch` | DTS sweet: `Speaker` и `Speaker2` AW88263S в `speaker_playback_dai`, `firmware-name` для ACF | Сначала в `sm7150-mainline/linux` (зависит от драйверных патчей и пути к ACF-прошивке). |
| `0005-arm64-dts-qcom-sm7150-xiaomi-fix-sd-cd-gpio-polarity.patch` | Исправление полярности `cd-gpios` для SD-карты sweet | Не относится к звуку; отправить в `sm7150-mainline/linux` отдельным DTS-фиксом. |
| `0006-asoc-aw88261-reduce-log-spam.patch` | `aw88261`: ретраи PLL/sysst в `dev_dbg`, одна ошибка `start failure` | Val Packett v2 `3/7`; включить в основную серию ASoC aw88261. |
| `0007-asoc-aw88261-add-tdm-support.patch` | `aw88261`: настройка TDM-слотов, форматы `DSP_A`/`DSP_B` | Val Packett v2 `2/7`; включить в серию ASoC aw88261. |
| `0008-asoc-aw88261-remove-volume-fade.patch` | `aw88261`: удалить программные fade-in/out и их контролы | Val Packett v2 `4/7`; включить в серию ASoC aw88261. |
| `0009-asoc-aw88261-start-synchronously.patch` | `aw88261`: убрать delayed work, запускать PA синхронно | Val Packett v2 `5/7`; проверено на legacy q6afe/LPASS, включить в ту же серию. |
| `0010-asoc-q6afe-remove-debug-printks.patch` | `q6afe`: удалить оставшиеся отладочные `printk` | Локальная чистка для дерева `sm7150-mainline` (printk есть в теге `v7.1_rc3`); отправить небольшим патчем в `sm7150-mainline`. |
| `0011-remoteproc-qcom-q6v5-report-repeated-handover-once.patch` | `qcom_q6v5`: повторный handover логируется один раз (`dev_err_once`) | Из `woodyst/surya-pmos` патча `0116`; отправить в remoteproc (`drivers/remoteproc/qcom_q6v5.c`). |
| `0012-watchdog-qcom-wdt-stop-boot-enabled-watchdog-on-suspend.patch` | `qcom_wdt`: останавливать/перезапускать boot-enabled watchdog на suspend | Отправить в Linux watchdog (`drivers/watchdog/qcom-wdt.c`). Без этого watchdog с `WDOG_HW_RUNNING` не останавливается на s2idle, и его bark-IRQ вызывает panic/ребут. |
| `0013-asoc-wcd937x-use-cansleep-for-reset-gpio.patch` | `wcd937x`: `gpiod_set_value_cansleep()` для reset GPIO | Локальный фикс для sm7150 LPASS LPI GPIO (может спать); отправить в ASoC WCD937x. |
| `0014-pinctrl-qcom-sm7150-lpass-lpi-fix-swr_tx_data-mux-on-gpio1.patch` | `pinctrl-sm7150-lpass-lpi`: `swr_tx_data` на `gpio1` в правильном слоте функции | Общий фикс pinctrl для `sm7150-lpass-lpi`; отправить в `sm7150-mainline` / Linux pinctrl. |
| `0015-arm64-dts-qcom-sm7150-add-lpass-macros-and-soundwire.patch` | `sm7150.dtsi`: узлы LPASS VA/TX/RX macro + `swr1`/`swr2` (без `dcodec`, PDC wake IRQ) | Отправить в `sm7150-mainline/linux` как базу для плат с WCD9375. |
| `0016-arm64-dts-qcom-sm7150-fix-wcd9375-reset-pinctrl.patch` | `sm7150.dtsi`: reset-пин WCD9375 как GPIO (не `cdc_pdm_rx`), без принудительного уровня | Включить в серию DTS sm7150 WCD937x. |
| `0017-arm64-dts-qcom-sm7150-xiaomi-common-pin-wcd9375-rails-to-1.8V.patch` | `sm7150-xiaomi-common.dtsi`: L10A/L15A = 1.8 В | Включить в серию DTS sm7150-xiaomi-common. |
| `0018-arm64-dts-qcom-sm7150-xiaomi-sweet-wire-up-wcd9375-microphone.patch` | DTS sweet: WCD9375/SoundWire, `MultiMedia2` + BE `WCD Capture`, маршруты микрофона, TX port mapping | Платозависимый; отправить в `sm7150-mainline/linux` после SoC DTS и драйверных патчей. |
| `0019-arm64-dts-qcom-sm7150-xiaomi-sweet-add-wcd9375-headphone-playback.patch` | DTS sweet: BE `WCD Playback` (`RX_CODEC_DMA_RX_0` → `wcd9375 0`/`swr1`/`lpass_rx_macro`), MM2 playback + MM3 capture, HP routing | Платозависимый; отправлять вместе с серией WCD9375. |
| `0020-pinctrl-qcom-sm7150-lpass-lpi-fix-swr_rx_data-mux-on-gpio5.patch` | `pinctrl-sm7150-lpass-lpi`: `swr_rx_data` на `gpio5` в правильном слоте функции | Общий фикс pinctrl; отправлять вместе с 0014. |
| `0021-asoc-qcom-q6dsp-clocks-guard-against-missing-drvdata-on-adsp-recovery.patch` | `q6dsp-lpass-clocks`: защита prepare/unprepare/vote от отсутствующего drvdata | Локальная защита при recovery ADSP; отправить в ASoC QCOM. |
| `0022-arm64-dts-qcom-sm7150-xiaomi-sweet-route-headset-mic-adc2-via-tx-swr-adc0.patch` | DTS sweet: `ADC2_OUTPUT` → `TX SWR_ADC0` для AMIC2/гарнитурного микрофона | Плата-специфичный quirk; отправить с серией DTS WCD9375 (mainline ожидает `TX SWR_ADC1`, но на sweet ADC2 приходит на `TX SWR_ADC0`). |

## Заметки для ревью в ASoC

- Compatible `awinic,aw88263s` нужен, потому что в sweet два усилителя
  AW88263S подключены к одной линии данных `PRIMARY_MI2S_RX`.
- Исправление масок boost-регистров (`~` в `aw88261_reg_force_set()`) не зависит
  от изменений частоты/громкости и должно идти первым коммитом серии, поскольку
  исправляет обрыв звука через ~0,1 с.
- DTS-патч `0004` держите отдельно от драйверных изменений; укажите путь
  `firmware-name` для ACF (`qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`) и
  fallback `/usr/lib/firmware/aw88261_acf.bin` (контейнер собирается из открытой
  таблицы регистров этого репозитория).
- Патчи `0006`–`0009` — оставшиеся upstream-патчи Val Packett v2
  (`2/7`–`5/7`); полный набор aw88261 — это `0001` + `0006`–`0009`.
- `0012` (`qcom_wdt` suspend) — общий баг: `qcom_wdt_suspend()` останавливает
  watchdog только при `watchdog_active()`, но включённый загрузчиком watchdog
  живёт через `WDOG_HW_RUNNING` без `WDOG_ACTIVE`; во сне его hrtimer не может
  его кормить, поэтому срабатывает bark/pretimeout.
- Перед отправкой проверьте серию:
  `make check-patches KERNEL_SRC=/path/to/clean/linux-v7.1_rc3`.
