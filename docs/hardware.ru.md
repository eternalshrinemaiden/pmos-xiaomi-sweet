# Заметки по аппаратуре и стоковой прошивке (звук xiaomi-sweet)

[English](hardware.md) | Русский

## Используемые стоковые образы MIUI

- Fastboot ROM: `sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz`
  (Android 13, MIUI 14 Global, MD5 `86d031c6926ef5ae5296ef2e412c0156`, ~7,1 ГБ).
- Локально распаковано в `artifacts/stock/miui/` и `artifacts/work/` (gitignored).

## Откуда взяты аудиоданные

- Стоковый DTBO (`images/dtbo.img`) содержит overlay sweet:
  `dtbo_19_00000000.dts` (в `artifacts/work/stock-dts/`).
  - Фрагмент 8: `dai_mi2s0` (`qcom,msm-mi2s-rx-lines = <1>`, `tx-lines = <2>`),
    pinctrl `gpio49/50/51/52` (`pri_mi2s_*`).
  - Фрагмент 10: два smart PA `awinic,aw88263s` на `i2c4` (`0x34` верхний динамик,
    `0x35` нижний динамик).
  - Узел кодека WCD937x присутствует в стоковом overlay; в mainline DTS sweet
    теперь подключён WCD9375 по SoundWire (см. ниже).
- Конфиги аудио вендора, извлечённые из `vendor.img` (в `artifacts/work/vendor-audio/`):
  - `etc/mixer_paths_wcd9375.xml`, `etc/mixer_paths_overlay_static.xml`
  - `etc/audio_platform_info.xml`, `etc/acdbdata/`
  - `lib/modules/audio_aw882xx.ko`, `audio_wcd937x.ko`, `audio_machine_talos.ko`
  - `lib64/hw/audio.primary.sm6150.so`
  - `firmware/awinic/aw882xx_pid_2032_acf.bin` (выбран для chip ID AW88263S `0x2032`,
    1304 байта). Стоковый бинарь хранится только локально
    (`artifacts/firmware/aw882xx_pid_2032_acf.bin`, gitignored); его
    декодированная таблица регистров отслеживается в репозитории как
    `firmware/acf/aw882xx_pid_2032_acf.txt`, а `scripts/mk-acf.py` собирает из неё
    бинарь байт-в-байт. ACF — это контейнер только с конфигурацией регистров
    (исполняемой прошивки нет; программируемого DSP у AW88263S нет): метаданные
    заголовка и четыре секции только с регистрами (Music/Receiver для каналов
    0/1, 45/44 пары `u16` регистр/значение), CRC8 на секцию. См.
    `firmware/README.ru.md`.
- В стоковом DTS также есть `wsa_macro` + `wsa881x` (SoundWire), а путь `handset`
  в `mixer_paths_wcd9375.xml` использует `WSA_CDC_DMA_RX_0`/`SpkrLeft`/
  `EAR SPKR PA Gain`; earpiece, вероятно, отдельный WSA881x, а не AW88263S.

## Текущая mainline-топология (этот репозиторий)

- Звуковая карта: `compatible = "qcom,sm8250-sndcard"`, `model = "Redmi Note 10 Pro"`.
- FE: `MultiMedia1` (`q6asmdai`).
- BE: `speaker_playback_dai`: `PRIMARY_MI2S_RX` → `speaker_amp` (0x34) + `bot_speaker_amp`
  (0x35).
- Подтверждённая разводка каналов: левый канал → верхний динамик (0x34, `Speaker`),
  правый канал → нижний динамик (0x35, `Speaker2`). Совпадает со стоковым
  `sound-channel = <0>/<1>`; перестановка в DTS не нужна.
- Драйвер усилителя: `sound/soc/codecs/aw88261.c`, пропатчен для `awinic,aw88263s`,
  PLL/частоты/разрядности, TLV-громкости, масок boost-регистров.
- Имя прошивки в DTS: `qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`.
- WCD9375/SoundWire (захват, Фаза 3):
  - `lpass_va_macro`, `lpass_tx_macro`, `lpass_rx_macro` и `swr1`/`swr2`
    (`qcom,soundwire-v1.5.1`) включены в DTS; `wcd9375` сбрасывается через
    `&lpass_tlmm 6` (`gpio24` в стоковом DT, active low), питания L10A/L15A — 1.8 В.
  - Линия данных TX SoundWire на `gpio1` должна быть в функции `swr_tx_data`;
    в mainline был неверный слот функции, исправлено встроенным патчем pinctrl (0014).
  - Тракт захвата: `MultiMedia2` (`hw:0,1`, q6asm DAI TX) → `TX_CODEC_DMA_TX_3`
    (q6afe) → `swr2`/`lpass_tx_macro` → WCD9375 TX (`0x3`) → `ADC1` ← `AMIC1`.
    TX port mapping — `<2 2 3 4>` (патч 0018, из surya 0040).
  - Проверено на sweet: `AMIC1 → ADC1 → SoundWire TX` пишет живой звук (loopback
    440 Гц с динамика, `scripts/test-microphone.sh`); работают `arecord -D hw:0,1`
    и PipeWire `Built-in Microphone`. Маршруты DMIC0/DMIC2 и AMIC2 (гарнитурный
    микрофон без гарнитуры) в первом тесте дали тишину.
  - `hexagonrpcd` нужен патченный + смонтированный `persist` с sensor registry
    (`scripts/setup-hexagonrpcd.sh`), иначе краш ADSP `sensor_process` через ~53 с
    роняет SoundWire и карта не пересоздаётся (`EBUSY`).

## Заметки по отладке

- Регистры усилителя через debugfs: `sudo mount -t debugfs none /sys/kernel/debug`, затем
  `sudo cat /sys/kernel/debug/regmap/4-0034/registers`.
  - Во время воспроизведения: `0x04 SYSCTRL = 0x3440` (включён/не замьючен),
    `0x02 SYSST = 0x0111` (PLL/клок в порядке), `0x05 SYSCTRL2 = 0x044c` при громкости 330.
  - `0x00 = 0x2032` (chip ID AW88263S).
- Управление громкостью: `amixer -c 0 cset name='Speaker PCM Playback Volume' 340`
  и аналогично для `Speaker2` (0 = −90 дБ mute, 360 = 0 дБ). UCM ставит 340, а
  громкость регулируется софтом через sink PipeWire. При 250 уровень в тестах был
  слишком тихим/нестабильным; оставляйте 340.
- Штатный 4-тоновый тест: см. `scripts/test-four-tone.sh` (амплитуда 0.08, громкость
  усилителей 340, sink 70%); не останавливайте сервисы
  PipeWire/pipewire-pulse/wireplumber во время тестов, иначе регулятор громкости
  рабочего стола может пропасть до перелогина.
- Проверка микрофона: `scripts/test-microphone.sh` проигрывает 2 с тон 440 Гц через
  динамик и записывает через PipeWire (`Built-in Microphone`), проверяя компоненту
  440 Гц (Goertzel). Вручную: `arecord -D hw:0,1 -f S16_LE -r 48000 -c 1` после
  установки `TX DEC0 MUX=SWR_MIC`, `TX SMIC MUX0=ADC0`, `ADC1_MIXER Switch=1`,
  `ADC1 Switch=1`, `TX_AIF1_CAP Mixer DEC0=1`, `MultiMedia2 Mixer TX_CODEC_DMA_TX_3=1`
  (UCM-глагол `HiFi` делает это сам). Проверить `ls /sys/bus/soundwire/devices`:
  `sdw:2:0:0217:010a:00:4` (RX), `sdw:3:0:0217:010a:00:3` (TX).
- Workaround `hexagonrpcd`: смонтировать `/mnt/vendor/persist` из
  `/dev/disk/by-partlabel/persist`, поставить патченный демон с `-P`, в drop-in
  `hexagonrpcd-adsp-rootpd`/`hexagonrpcd-adsp-sensorspd` прописать
  `-R /usr/share/qcom/sm7150/Xiaomi/sweet -P /mnt/vendor/persist/sensors/registry/`
  и права на запись в `persist/sensors`. Всё это делает `scripts/setup-hexagonrpcd.sh`;
  проверять отсутствие `sensor_process`/`ASoC error (-16)` в `dmesg` и наличие
  карты в `/proc/asound/cards` после >100 с uptime.
- Критический баг обрывов был в `aw88261_reg_force_set()`: маски BSTCTRL передавались
  в `regmap_update_bits()` без `~`, затирая несвязанные биты. Применение upstream
  патча 6/7 (`fix incorrect masks for boost regs`) вернуло звук полной длительности.
