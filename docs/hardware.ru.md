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
  - Узел кодека WCD937x присутствует в стоковом overlay (наушники/микрофоны в
    mainline DTS sweet ещё не подключены).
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
- Критический баг обрывов был в `aw88261_reg_force_set()`: маски BSTCTRL передавались
  в `regmap_update_bits()` без `~`, затирая несвязанные биты. Применение upstream
  патча 6/7 (`fix incorrect masks for boost regs`) вернуло звук полной длительности.
