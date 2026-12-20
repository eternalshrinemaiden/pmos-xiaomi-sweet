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
- Перед отправкой проверьте серию:
  `make check-patches KERNEL_SRC=/path/to/clean/linux-v7.1_rc3`.
