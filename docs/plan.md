# План развития звукового стека xiaomi-sweet

Рабочий план для Xiaomi Redmi Note 10 Pro (`sweet`, SM7150) на postmarketOS / mainline
Linux (`sm7150-mainline/linux`, `v7.1_rc3`). Основан на состоянии репозитория после
коммита `293505a` и заметках `AGENTS.md`.

## Текущее состояние (база)

- Основной динамик работает в ALSA (`hw:0,0`) и PipeWire/GNOME.
- В `patches/linux/`:
  - `0001` — `aw88261`: `awinic,aw88263s`, PLL/sample rate/bit width, TLV-громкость,
    фикс масок boost-регистров (главная причина обрывов ~0.1 с);
  - `0002` — `q6asm`: сброс позиций при prepare, wrap `hw_ptr`;
  - `0003` — `sm8250`: `set_fmt()` для всех codec DAI в BE-линке;
  - `0004` — DTS sweet: оба AW88263S (`Speaker`/`Speaker2`) в `speaker_playback_dai`,
    ACF `firmware-name`.
- Усилители: два `awinic,aw88263s` на `i2c4`: top `0x34` (`speaker_amp`, канал 0),
  bottom `0x35` (`bot_speaker_amp`, канал 1). ACF `aw882xx_pid_2032_acf.bin`
  собирается из открытой таблицы `firmware/acf/aw882xx_pid_2032_acf.txt` скриптом
  `scripts/mk-acf.py` (байт-в-байт совпадает со стоковым бинарём; сам стоковый
  бинарь в git не входит).
- UCM: `Xiaomi/sweet/HiFi.conf` + `conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`.
  Сейчас описан только `Speaker`, `PRI_MI2S_RX Audio Mixer MultiMedia1 1`,
  громкость усилителей `340` (−5 дБ).
- WCD9375 в mainline sweet DTS ещё не подключён; на surya (`woodyst/surya-pmos`) есть
  рабочий bring-up WCD9375/SoundWire и `q6voice`, который можно использовать как основу.
- Известные проблемы: гонка LPASS при загрузке (иногда нет звуковой карты), шумные
  ретраи PLL, не проверены стерео/баланс и suspend/resume.

---

## Фаза 1. Динамик: стерео, каналы, громкость, UCM

**Цель:** убедиться, что оба усилителя реально звучат, каналы L/R не перепутаны,
зафиксировать удобную и безопасную конфигурацию UCM.

- [x] Проверить, что каждый усилитель работает независимо: заглушить `Speaker`
      (`amixer -c 0 cset name='Speaker PCM Playback Volume' 0`) и `Speaker2`, сыграть
      тон; убедиться, что при глушении одного второй звучит.
      Итог: управление `PCM Playback Volume` 0 глушит соответствующий усилитель,
      340 — рабочий уровень; оба AW88263S исправны.
- [x] Проверить стерео: сыграть тон только в левом/правом канале, поочерёдно глуша
      усилители, определить, какой усилитель (top 0x34 / bottom 0x35) на каком канале.
      Не менять mux-селекторы вне UCM во время теста (на surya это ломало стерео).
      Итог (подтверждено на слух и записью микрофона ПК): LEFT → верхний динамик
      (`Speaker`, 0x34, `audio-channel = <0>`), RIGHT → нижний динамик
      (`Speaker2`, 0x35, `audio-channel = <1>`). Разводка корректна, менять DTS не нужно.
- [x] Сверить с стоковыми `mixer_paths_wcd9375.xml` / `audio_platform_info.xml`:
      назначение каналов top/bottom, наличие отдельного earpiece/receiver.
      Итог: стоковые `sound-channel` 0/1 совпадают с нашей разводкой top/bottom;
      в стоке также есть `wsa_macro` + `wsa881x` и путь `handset` через
      `WSA_CDC_DMA_RX_0`/`SpkrLeft`/`EAR SPKR PA Gain` — earpiece, вероятно, отдельный
      WSA881x по SoundWire, а не AW88263S (учесть в Фазе 3).
- [x] При необходимости исправить `awinic,audio-channel` / `sound-name-prefix` в DTS
      и пересобрать DTB. Не потребовалось.
- [x] Довести UCM: добавлено `PlaybackChannels 2` для `Speaker`, комментарий с
      разводкой каналов; `cset` уровней оставлены 340 (на 340 звук стабильный;
      при 250 наблюдались обрывы/слишком тихий уровень). Громкость — софтом PipeWire.
- [x] Прогнать штатный 4-тоновый тест (`scripts/test-four-tone.sh`, уровень снижен:
      амплитуда 0.08, усилители 340, sink 70%). Итог: все 4 тона (ALSA 440, ALSA 880,
      PipeWire 880, PipeWire 440) отыграли полные ~2 с без обрывов; запись с микрофона
      ПК это подтверждает.

**Критерий готовности:** 4-тоновый тест проходит; L/R приходят в правильные динамики;
каждый усилитель проверен отдельно; UCM не содержит конфликтующих `cset`.

---

## Фаза 2. Стабильность: гонка LPASS, suspend/resume, шум PLL

**Цель:** убрать «иногда после перезагрузки нет карты», проверить suspend/resume,
снизить шум в dmesg.

- [ ] Собрать статистику: 10 перезагрузок, проверять `/proc/asound/cards` и
      `dmesg | grep -E "lpass-lpi-pinctrl|MultiMedia1|q6afe|q6afecc"`.
- [ ] Диагностировать `qcom-sm7150-lpass-lpi-pinctrl: Failed to get clk 'core'`:
      `drivers/pinctrl/qcom/pinctrl-lpass-lpi.c` использует `devm_clk_bulk_get_optional`
      и `clk_bulk_prepare_enable`; проверить, возвращается ли `-EPROBE_DEFER` и почему
      проглатывается. Возможные решения: корректный deferred probe/порядок probe
      `q6afecc`/`lpass_tlmm`.
- [ ] Учесть разницу с `surya 0032`: удаление `dcodec` vote из LPASS-макросов лечит
      таймаут probe макросов (актуально после Фазы 3), а не саму гонку pinctrl.
- [ ] Проверить suspend/resume: `systemctl suspend`, пробуждение, 4-тоновый тест и
      dmesg на краши ADSP. При проблемах смотреть runtime PM `q6asm`/`q6afe`/макросов
      (в surya: `0120` runtime PM macro/dcodec votes, wireplumber `55-no-suspender.conf`).
- [ ] Применить upstream v2 Val Packett по одному: `3/7` (log spam) — безопасно,
      `2/7` TDM, `4/7` fade — с проверкой, `5/7` async start — осторожно (legacy
      `q6afe` может стартовать раньше I2S-клока).
- [ ] Оформить фиксы в `patches/linux/0005+`, обновить `series` и `make check-patches`.

**Критерий готовности:** 10/10 загрузок с рабочей картой (или точная диагностика),
5/5 suspend/resume, нет спама `check pll lock fail`/таймаутов.

---

## Фаза 3. WCD9375 + SoundWire: микрофоны, наушники, гарнитура, earpiece

**Цель:** полноценный звук устройства: встроенные микрофоны, 3.5 мм наушники с jack
detection, гарнитурный микрофон, earpiece.

Основа — `woodyst/surya-pmos`:
- `0031` — DTS `sm7150.dtsi`: `lpass_va/tx/rx_macro`, `swr1/swr2`, `wcd9375`,
  capture DAI-link (`TX_CODEC_DMA_TX_3`);
- `0032` — убрать `dcodec` vote, правильные `RX_CORE_MCLK`;
- `0033` — `wcd937x`: cansleep-доступ;
- `0034–0039` — SoundWire interrupts, reset GPIO/pinctrl, питание, wake IRQ,
  pinctrl `swr_tx_data`;
- `0040` — TX port mapping;
- `device/audio/HiFi.conf` — примеры маршрутов Mic/Speaker/Earpiece.

Адаптация под sweet по стоковому `artifacts/work/stock-dts/dtbo_19_00000000.dts`:
- reset: `wcd937x_rst_gpio` = LPI `gpio24` (`lpi_wcd937x_reset_active/sleep`, func2);
- питания: `L10A`, `L15A`, `BOB`;
- проверить в `sm7150.dtsi` pinctrl `tx_swr_active`/`rx_swr_active`/`wcd9375_reset_*`.

Подшаги:

1. **Микрофон**
   - [ ] Добавить LPASS-макросы, SWR, WCD9375 и capture DAI-link в DTS.
   - [ ] Расширить `build-modules.sh`/`install-modules.sh` модулями
         `snd-soc-wcd937x`, `snd-soc-wcd937x-sdw`, `lpass-*-macro`, `soundwire-*`.
   - [ ] UCM `Mic` на `MultiMedia2`/`hw:0,1` (`TX DEC0 MUX=SWR_MIC`,
         `TX SMIC MUX0=ADC0`, `ADC1 Switch`).
   - [ ] Проверить `arecord -D hw:0,1`, определить физические микрофоны sweet по
         стоковым конфигам (нижний/верхний/DMIC).
2. **Наушники + jack detection**
   - [ ] Playback BE через WCD9375 (`RX_CODEC_DMA_RX_0` → `swr1` → `lpass_rx_macro` →
         `wcd937x RX`, `HPHL_OUT`/`HPHR_OUT`).
   - [ ] UCM `Headphones`; проверить MBHC/jack (`wcd937x.c` содержит `wcd_mbhc` и
         `snd_soc_jack`), довести до machine driver/UCM (`JackControl`, `JackHWMute`).
   - [ ] Авто-переключение Speaker ↔ Headphones в WirePlumber/UCM.
3. **Гарнитурный микрофон**
   - [ ] AMIC2/3 + MIC BIAS, отдельный маршрут захвата.
4. **Earpiece/receiver**
   - [ ] По стоковому `mixer_paths_wcd9375.xml` выяснить тракт: в стоке `handset`
         использует `WSA_CDC_DMA_RX_0`, `SpkrLeft`, `EAR SPKR PA Gain`, а в DTS есть
         `wsa_macro` и `wsa881x` (SoundWire SWR0). Вероятно, earpiece — отдельный
         WSA881x, а не AW88263S; проверить и добавить UCM `Earpiece`.

**Критерий готовности:** запись с встроенного микрофона; наушники играют и
переключаются автоматически; гарнитурный микрофон работает; earpiece работает;
основной динамик не сломан.

---

## Фаза 4. Голосовые вызовы

- [ ] Порт `q6voice` из surya (`0029`, `0030`, `0052–0058`, `0083–0093`), UCM
      `VoiceCall.conf`, `q6voiced`/callaudiod.
- [ ] Проверить uplink/downlink через modem+ADSP.
- [ ] Опционально: echo cancellation (`hexagonrpcd`/SMECNS) по мере необходимости.

Зависит от Фазы 3; делать только после стабильных микрофона и наушников.

---

## Фаза 5. Оформление и регрессии

- [ ] Проверить Bluetooth-аудио (A2DP/HFP); при необходимости отдельно взять
      WCN3990/SLIMBus патчи из surya.
- [ ] Обновить `patches/linux/` (+ `series`), `README.md`, `AGENTS.md`,
      `docs/hardware.md`; проверить `make check-patches`.
- [ ] Убрать остатки PulseAudio на телефоне (`90-sweet-alsa-card.pa`, udev-правило).
- [x] Подготовить упаковку для распространения: `packaging/pmaports/` (overlay
      `linux-postmarketos-qcom-sm7150` + пакет `xiaomi-sweet-audio`), заметки
      `packaging/upstream/`, `make check-packaging`; русские переводы документации.
- [ ] Подготовить и отправить upstream-серию: aw88261 (sample rate/bit width, log spam,
      boost masks, TLV volume), DTS sweet, UCM (MR/PR в pmaports, sm7150-mainline,
      alsa-ucm-conf, upstream Linux).

---

## Риски и правила работы

- Любые изменения DTB/модулей на телефоне — только с бэкапом в `/home/user/kbackup`
  и доступом к SSH/fastboot для отката.
- Сборка модулей идёт нативно на телефоне в `/home/user/kbuild` (`LLVM=1`, clang
  22.1.3, `KBUILD_MODPOST_WARN=1`, `CONFIG_MODVERSIONS` отключён).
- При тестах звука **не останавливать** `pipewire`/`pipewire-pulse`/`wireplumber`,
  чтобы GNOME/phosh не терял устройство; для прямого ALSA ждать idle-suspend ~6 с.
- Штатная проверка — 4-тоновая последовательность (`scripts/test-four-tone.sh`):
  ALSA 440 → ALSA 880 → PipeWire-Pulse 880 → PipeWire-Pulse 440.
