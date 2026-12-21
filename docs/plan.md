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
      амплитуда 0.01 (ранее 0.08), усилители 340, sink 70%). Итог: все 4 тона (ALSA 440, ALSA 880,
      PipeWire 880, PipeWire 440) отыграли полные ~2 с без обрывов; запись с микрофона
      ПК это подтверждает.

**Критерий готовности:** 4-тоновый тест проходит; L/R приходят в правильные динамики;
каждый усилитель проверен отдельно; UCM не содержит конфликтующих `cset`.

---

## Фаза 2. Стабильность: гонка LPASS, suspend/resume, шум PLL

**Цель:** убрать «иногда после перезагрузки нет карты», проверить suspend/resume,
снизить шум в dmesg.

- [x] Собрать статистику: 10 перезагрузок, проверять `/proc/asound/cards` и
      `dmesg | grep -E "lpass-lpi-pinctrl|MultiMedia1|q6afe|q6afecc"`.
      Итог: 10/10 загрузок создали карту `Redmi Note 10 Pro`.
- [x] Диагностировать `qcom-sm7150-lpass-lpi-pinctrl: Failed to get clk 'core'`:
      это не ошибка, а причина deferred probe (`-EPROBE_DEFER`) в ожидании
      `q6afecc`; `MultiMedia1: error getting cpu dai name` — то же ожидание
      `q6asmdai`. Реальные (редкие, 2 из ~25 старых загрузок) сбои без карты:
      ADSP поднялся, но не опубликовал audio PD/`apr_audio_svc`, поэтому
      `q6afe/q6asm/q6afecc` не появились; перезагрузка или восстановление ADSP
      после PDM-краша лечат.
- [x] Учесть разницу с `surya 0032`: удаление `dcodec` vote из LPASS-макросов лечит
      таймаут probe макросов (актуально после Фазы 3), а не саму гонку pinctrl.
- [x] Проверить suspend/resume: `systemctl suspend`, пробуждение, 4-тоновый тест и
      dmesg на краши ADSP. Итог: 5/5 реальных циклов s2idle (9–17 с), после каждого
      4-тоновый тест проходит. По пути найдены и исправлены: wake от
      `88c000.serial` (udev-правило), `qcom_wdt` не останавливал boot-enabled
      watchdog (`WDOG_HW_RUNNING`) на suspend (патч 0012), `hexagonrpcd-adsp-sensorspd`
      не перезапускался после сна (system-sleep hook).
- [x] Применить upstream v2 Val Packett по одному: применены и проверены `3/7`
      log spam (0006), `2/7` TDM (0007), `4/7` fade (0008), `5/7` sync start (0009);
      на legacy q6afe синхронный старт работает, `start failure` в тонах нет.
- [x] Оформить фиксы в `patches/linux/0005+`, обновить `series` и `make check-patches`:
      добавлены 0006–0012 (включая чистку `q6afe` printk и дедупликацию handover),
      `make check-patches` теперь применяет серию к временному индексу; обновлены
      packaging и документация.

Дополнительно: `make check-patches` проверяет всю серию последовательно через
временный git-индекс (независимо от состояния рабочего дерева `KERNEL_SRC`).
Известный внешний дефект `hexagonrpcd` 0.4.0 (ADSP `sensor_process` падал по
USER-PD DOG из-за read-only sensor registry) закрыт в Фазе 3: патченный
`hexagonrpcd` + `persist` + упорядочивание запуска sensorspd после rootpd
(`scripts/setup-hexagonrpcd.sh`) дают 10/10 успешных загрузок; см. Фазу 3.

**Критерий готовности:** 10/10 загрузок с рабочей картой ✔, 5/5 suspend/resume ✔,
спам `check pll lock fail` убран ✔ (осталась одна агрегированная `start failure`
на стартовую попытку без маршрута).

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

1. **Микрофон** — базово выполнено 2026-12-20
   - [x] Добавить LPASS-макросы, SWR, WCD9375 и capture DAI-link в DTS:
         патчи `0013` (cansleep reset), `0014` (pinctrl `swr_tx_data` на gpio1),
         `0015` (LPASS VA/TX/RX macro + swr1/swr2, без `dcodec`, с pdc wake IRQ),
         `0016` (reset GPIO как gpio), `0017` (L10A/L15A = 1.8 В),
         `0018` (DTS sweet: WCD9375, swr1/swr2 кодеки, MM2 + `WCD Capture` DAI-link,
         audio-routing). В sweet reset — `&lpass_tlmm 6` (`gpio24` в стоке),
         TX port mapping `<2 2 3 4>`.
   - [x] Расширить `build-modules.sh`/`install-modules.sh` модулями
         `snd-soc-wcd937x`, `snd-soc-wcd937x-sdw`, `wcd-common/mbhc/classh`,
         `lpass-*-macro`, `soundwire-bus/qcom`; туда же добавлена сборка/установка
         `vmlinuz.efi` (pinctrl-фикс `0014` встроен в ядро).
   - [x] UCM `Mic` на `MultiMedia3`/`hw:0,2` (`TX DEC0 MUX=SWR_MIC`,
         `TX SMIC MUX0=ADC0`, `ADC1 Switch`; изначально было на MM2/hw:0,1, затем
         перенесено при добавлении WCD playback на MM2); проверено `alsaucm` и
         PipeWire (`Built-in Microphone`).
   - [x] Проверить захват: WCD9375/SWR2 поднялись, `MultiMedia2 capture`,
         `sdw:2:...`/`sdw:3:...`, Headset Jack input; `AMIC1 -> ADC1 -> SoundWire TX
         -> DEC0 -> MultiMedia2` даёт живой сигнал. Проверено loopback: тон 440 Гц с
         динамика через AMIC1 (`scripts/test-microphone.sh`, Goertzel ~230,
         после тона — шум). DMIC0/DMIC2 в стоковой маршрутизации sweet
         отсутствуют (дают тишину); второй встроенный микрофон — AMIC3 (ADC2).
   - [x] Верхний микрофон (2026-12-21): `AMIC3 -> ADC2` (MUX `INP3`) ->
         `TX SWR_ADC0` -> `TX DEC0` -> `MultiMedia3` (`hw:0,2`). В стоковом
         `mixer_paths_overlay_static.xml` `handset-mic` использует ровно AMIC1
         (ADC1) + AMIC3 (ADC2 INP3). UCM `Top Mic` (CapturePCM `hw:0,2`,
         CaptureChannels 1, CaptureVolume `ADC2 Volume`, ConflictingDevice с
         `Mic`/`Headset Mic`) проверен `scripts/test-top-mic.sh`: тихий тон
         440 Гц с динамика, Goertzel ~19 (порог 10) при amplitude 0.01.
   - [x] Стабильность ADSP (2026-12-21): до этого ADSP `sensor_process` падал
         через ~53 с после каждого старта (read-only sensor registry у
         `hexagonrpcd` 0.4.0), а с WCD9375/SoundWire карта после этого не
         пересоздавалась (`IRQ sync failed to resume: -16`, `failed to
         instantiate card -16`). Исправлено: патченный `hexagonrpcd` (патчи
         `packaging/hexagonrpcd/0001–0006`), монтирование `persist` в
         `/mnt/vendor/persist`, drop-in с
         `-R /usr/share/qcom/sm7150/Xiaomi/sweet -P /mnt/vendor/persist/sensors/registry/`,
         `chmod -R a+rwX` на `persist/sensors`; скрипт
         `scripts/setup-hexagonrpcd.sh`. Оставшийся stall (~половина загрузок,
         `sensor_process` не запрашивал файлы) оказался гонкой FastRPC-attach:
         в «плохих» загрузках sensorspd (`INIT_ATTACH_SNS`) успевал подключиться
         раньше rootpd (`INIT_ATTACH`), в «хороших» — rootpd был первым.
         Drop-in `wait-rootpd.conf` для sensorspd
         (`After=hexagonrpcd-adsp-rootpd.service`, `ExecStartPre=/bin/sleep 1`)
         дал 10/10 успешных загрузок (карта и sensorspd живы после >100 с,
         запросы к registry идут). Ранний старт сервисов (`Before=sysinit.target`)
         по-прежнему не используется (риск блокировки загрузки).
2. **Наушники + jack detection** — базово выполнено 2026-12-20
   - [x] Playback BE через WCD9375 (`RX_CODEC_DMA_RX_0` → `swr1` → `lpass_rx_macro` →
         `wcd937x RX`), MM2 для WCD playback и MM3 для захвата (патч `0019`):
         `wcd-playback-dai-link`, `MultiMedia2`/`MultiMedia3`, audio-routing
         `IN1_HPHL ← HPHL_OUT`, `IN2_HPHR ← HPHR_OUT`, RX port mapping `<1 2 3 4 5>`.
   - [x] Исправлен pinctrl RX SWR: на `gpio5` (`rx_swr_data`, data1) функция стояла
         в неверном слоте (патч `0020`); без него RX SoundWire читал с ошибками
         (`read underflow`, `DPN_PortCtrl` write failed, `-EIO`).
   - [x] UCM `Headphones` (`hw:0,1`, `PlaybackChannels 2`) с `JackControl
         "Headphone Jack"` и `JackHWMute "Speaker"`; EnableSequence по upstream:
         `RX_HPH PWR Mode LOHIFI`, `RX HPH Mode CLS_H_LOHIFI`, `RX_MACRO RX0/1 MUX
         AIF1_PB`, `HPHL/HPHR_RDAC Switch`, `HPHL/HPHR Volume 20`, `HPHL/HPHR Switch`.
         Mic перенесён на `MultiMedia3` (`hw:0,2`).
   - [x] Проверено с подключёнными наушниками: PipeWire автоматически выбирает
         `HiFi__Headphones__sink` по jack, тон 440 Гц звучит чисто (проверено на слух
         при sink 40%), системные звуки GNOME при изменении громкости идут в наушники;
         `JackHWMute`/jack (`Headphone Jack=on`, `HPH Type=2`) работают.
   - [x] Workaround runtime PM SoundWire: после autosuspend (3 с) контроллер
         `qcom-soundwire` не восстанавливает команды чтения (ошибки `-5` при
         `sdw_update_no_pm`); udev-правило `suspend/92-sdw-no-pm.rules` держит
         `62ed0000.soundwire`/`62ef0000.soundwire` в `power/control=on` — без него
         playback падает на `snd_soc_link_prepare`. Долгосрочно — исправить
         `swrm_runtime_resume` в ядре.
   - [x] Защита от зависания при падении ADSP: `clk_q6dsp_prepare` падал по NULL
         (`dev_get_drvdata` = NULL у устаревшего clk при перерегистрации после
         recovery), патч `0021` добавляет проверку. Эксперимент с ранним стартом
         `hexagonrpcd` (`early.conf`, `Before=sysinit.target`) откачен: не помог и
         рисковал блокировкой загрузки.
   - [x] Авто-переключение Speaker ↔ Headphones при выдёргивании/вставке наушников
         подтверждено пользователем (22.12).
   - [x] Гарнитурный микрофон (TRRS AMIC2/ADC2) работает 21.12:
         `AMIC2 → ADC2 → SoundWire TX (TX SWR_ADC0) → DEC0 → MultiMedia3`.
         Эмпирически ADC2 приходит на `TX SWR_ADC0` (патч `0022`); прежний
         mainline-маршрут `ADC2_OUTPUT → TX SWR_ADC1` давал цифровую тишину.
         MIC BIAS оставлен 1.8 В: вариант 2.75 В (как в стоке) ломал MBHC
         (Mic Jack off, impedance ramp errors). При 1.8 В `Headphone Jack=on`,
         `Mic Jack=on`; UCM `Headset Mic` с `JackControl "Mic Jack"` и
         `ConflictingDevice ["Mic"]` автоматически становится источником PipeWire
         вместо встроенного микрофона. Loopback 440 Гц через PipeWire
         (`Headset Microphone`) даёт Goertzel ~87.
3. **Гарнитурный микрофон** — выполнено 2026-12-21
   - [x] AMIC2/ADC2 + MIC BIAS2, маршрут захвата `TX SWR_ADC0` (патч `0022`),
         UCM `Headset Mic`, авто-выбор источника по `Mic Jack`; проверено
         loopback-тоном 440 Гц через PipeWire и на слух/в ALSA.
4. **Earpiece/receiver** — выполнено 2026-12-21
   - [x] Тракт определён: base `mixer_paths_wcd9375.xml` содержит WSA-маршрут, но
         overlay sweet (`dtbo_19`) отключает `wsa_macro`/`wsa_spkr_en`
         (`qcom,wsa-max-devs = <0>`), а `mixer_paths_overlay_static.xml` задаёт
         `handset`: `aw_dev_0_prof = Receiver`, `aw_dev_0_switch = Enable` —
         earpiece это верхний AW88263S (`0x34`) в ACF-профиле `Receiver`
         (profile 10), нижний усилитель выключен. В ACF уже были профили
         Music/Receiver для обоих каналов; драйвер `aw88261` отдаёт их как
         `Speaker Profile Set` / `Speaker2 Profile Set` (enum `Music`, `Receiver`).
   - [x] UCM `Earpiece` (`hw:0,0`, ConflictingDevice `Speaker`):
         `Speaker Profile Set = Receiver`, `Speaker2 Profile Set = Music`,
         `Speaker PCM Playback Volume = 240` (~−30 дБ), `Speaker2 = 0` (mute);
         DisableSequence возвращает `Speaker`/`Speaker2` в Music/340.
         `Speaker` EnableSequence явно возвращает Music/340. Проверено через
         `alsaucm`/amixer и debugfs во время воспроизведения: верхний
         `0x04=0x04c0`, `0x05=0x1140`, нижний `0x05=0x07c0` (mute). Скрипт
         теста — тихий loopback 440 Гц (amplitude 0.01).

**Критерий готовности:** запись с встроенного микрофона; наушники играют и
переключаются автоматически; гарнитурный микрофон работает; earpiece работает;
основной динамик не сломан.

Статус на 2026-12-21 (обновлено): встроенный микрофон (AMIC1/ADC1, `MultiMedia3`/`hw:0,2`),
верхний микрофон (AMIC3/ADC2 INP3, UCM `Top Mic`), наушники (WCD9375 RX + jack
detection + UCM `Headphones`, auto-switch), гарнитурный микрофон (AMIC2/ADC2 +
UCM `Headset Mic`, auto-switch по `Mic Jack`) и earpiece (верхний AW88263S в
профиле `Receiver`, UCM `Earpiece`) работают в ALSA и PipeWire/ALSA; основной
динамик не сломан; обход runtime PM SoundWire внедрён; гонка attach ADSP
устранена (10/10 загрузок). Остаются: голосовые вызовы (Фаза 4), голосовая
маршрутизация/echo cancellation, Bluetooth-аудио и upstream-оформление (Фаза 5).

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
