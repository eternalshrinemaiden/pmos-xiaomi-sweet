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
- В стоковом DTS есть `wsa_macro` + `wsa881x` (SoundWire), но overlay sweet
  отключает их (`qcom,wsa-max-devs = <0>`), а `mixer_paths_overlay_static.xml`
  направляет `handset` на верхний AW88263S (`aw_dev_0_prof = Receiver`).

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
  - Тракт захвата: `MultiMedia3` (`hw:0,2`, q6asm DAI TX) → `TX_CODEC_DMA_TX_3`
    (q6afe) → `swr2`/`lpass_tx_macro` → WCD9375 TX (`0x3`) → `ADC1` ← `AMIC1`.
    TX port mapping — `<2 2 3 4>` (патч 0018, из surya 0040).
  - Воспроизведение в наушники: `MultiMedia2` (`hw:0,1`) → `RX_CODEC_DMA_RX_0`
    (q6afe) → `swr1`/`lpass_rx_macro` → WCD9375 RX (`0x4`) → `HPHL`/`HPHR`;
    DAPM-маршруты `IN1_HPHL ← HPHL_OUT`, `IN2_HPHR ← HPHR_OUT` (патч 0019),
    RX port mapping `<1 2 3 4 5>`. Для data1 RX SoundWire на `gpio5` также
    исправлен слот функции pinctrl (патч 0020, `swr_rx_data` на func2); без него
    чтения падают с `-EIO`/`read underflow`/`DPN_PortCtrl register write failed`.
  - UCM `Headphones`: `RX_HPH PWR Mode LOHIFI`, `RX HPH Mode CLS_H_LOHIFI`,
    `RX_MACRO RX0/1 MUX AIF1_PB`, `RX INT0/1 ...`, `HPHL/HPHR_RDAC Switch`,
    `HPHL/HPHR Volume 20`, `HPHL/HPHR Switch`, `JackControl "Headphone Jack"`,
    `JackHWMute "Speaker"`. Проверено: PipeWire сам выбирает Headphones sink,
    тон 440 Гц чистый, системные звуки громкости GNOME идут в наушники.
  - Гарнитурный микрофон (TRRS): `AMIC2 → ADC2 → SoundWire TX`, на sweet данные
    приходят на TX macro через `TX SWR_ADC0` (маршрут карты `"TX SWR_ADC0",
    "ADC2_OUTPUT"`, патч `0022`; mainline-маршрут `ADC2_OUTPUT → TX SWR_ADC1` на
    sweet давал цифровую тишину). MIC BIAS оставлен 1.8 В: вариант 2.75 В как в
    стоковом DTB ломал MBHC (`Mic Jack` off, ошибки impedance ramp). UCM
    `Headset Mic` использует `JackControl "Mic Jack"` и `ConflictingDevice
    ["Mic"]`; с TRRS-гарнитурой `Headphone Jack=on`, `Mic Jack=on`, PipeWire
    оставляет только `HiFi__Headset_Mic__source` и выбирает его default.
    Проверено loopback-тоном 440 Гц через PipeWire (Goertzel ~87).
  - Earpiece: UCM `Earpiece` ставит `Speaker Profile Set` в ACF-профиль
    `Receiver` верхнего AW88263S (`0x34`), громкость `Speaker2` (нижний `0x35`)
    в 0 и играет `hw:0,0` с громкостью 240 (~−30 дБ). Проверено через debugfs:
    верхний `0x04=0x04c0`, `0x05=0x1140`, нижний `0x05=0x07c0` (mute), и тихий
    loopback 440 Гц. ConflictingDevice с `Speaker`.
  - Верхний микрофон: WCD9375 `AMIC3 -> ADC2` (MUX `INP3`) -> `TX SWR_ADC0`
    -> `TX DEC0` -> `MultiMedia3` (`hw:0,2`). UCM `Top Mic` даёт отдельный
    источник PipeWire; проверено `scripts/test-top-mic.sh` (loopback 440 Гц с
    динамика). В стоке sweet нет DMIC-маршрутов; второй встроенный микрофон —
    AMIC3 (в стоковом `handset-mic` используется вместе с AMIC1).
  - Workaround runtime PM SoundWire: после autosuspend (3 с) `qcom-soundwire`
    теряет рабочие чтения команд, поэтому `suspend/92-sdw-no-pm.rules` держит
    `62ed0000.soundwire`/`62ef0000.soundwire` в `power/control=on`; без него
    playback падает на `snd_soc_link_prepare` с `-EIO`. Долгосрочное решение —
    исправить `swrm_runtime_resume` в ядре.
  - Проверено на sweet: `AMIC1 → ADC1 → SoundWire TX` пишет живой звук (loopback
    440 Гц с динамика, `scripts/test-microphone.sh`); работают `arecord -D hw:0,2`
    и PipeWire `Built-in Microphone`. DMIC0/DMIC2 в стоковой маршрутизации sweet
    отсутствуют и дают тишину; AMIC2 — гарнитурный микрофон.
  - `hexagonrpcd` нужен патченный + смонтированный `persist` с sensor registry
    (`scripts/setup-hexagonrpcd.sh`). Периодический `sensor_process` `USER-PD DOG
    detects stalled initialization` (~53 с после загрузки) был гонкой FastRPC
    `INIT_ATTACH*` rootpd и sensorspd: если sensorspd подключался первым, sensor
    init вообще не запрашивал файлы. Запуск sensorspd после rootpd (`After=
    hexagonrpcd-adsp-rootpd.service` + `ExecStartPre=/bin/sleep 1`) исправил 10/10
    тестовых загрузок. NULL-проверка в `clk_q6dsp_prepare` (патч 0021)
    предотвращает kernel oops/зависание при recovery ADSP во время аудио.

## Заметки по отладке

- Регистры усилителя через debugfs: `sudo mount -t debugfs none /sys/kernel/debug`, затем
  `sudo cat /sys/kernel/debug/regmap/4-0034/registers`.
  - Во время воспроизведения: `0x04 SYSCTRL = 0x3440` (включён/не замьючен),
    `0x02 SYSST = 0x0111` (PLL/клок в порядке), `0x05 SYSCTRL2 = 0x044c` при громкости 330.
  - Earpiece (верхний `Receiver`, громкость 240): `0x04 = 0x04c0`,
    `0x05 = 0x1140`; нижний замьючен при громкости 0: `0x05 = 0x07c0`.
  - `0x00 = 0x2032` (chip ID AW88263S).
- Управление громкостью: `amixer -c 0 cset name='Speaker PCM Playback Volume' 340`
  и аналогично для `Speaker2` (0 = −90 дБ mute, 360 = 0 дБ). UCM ставит 340, а
  громкость регулируется софтом через sink PipeWire. При 250 уровень в тестах был
  слишком тихим/нестабильным; оставляйте 340.
- Штатный 4-тоновый тест: см. `scripts/test-four-tone.sh` (амплитуда 0.01, громкость
  усилителей 340, sink 70%); не останавливайте сервисы
  PipeWire/pipewire-pulse/wireplumber во время тестов, иначе регулятор громкости
  рабочего стола может пропасть до перелогина.
- Проверка микрофона: `scripts/test-microphone.sh` проигрывает 2 с тон 440 Гц через
  Speaker sink и записывает default-источник PipeWire, проверяя компоненту 440 Гц
  (Goertzel). Обычно это встроенный микрофон, а с подключённой TRRS-гарнитурой
  `Mic Jack` выбирает `Headset Microphone`. Вручную: `arecord -D hw:0,2 -f S16_LE -r 48000 -c 1` после
  установки `TX DEC0 MUX=SWR_MIC`, `TX SMIC MUX0=ADC0`, `ADC1_MIXER Switch=1`,
  `ADC1 Switch=1`, `TX_AIF1_CAP Mixer DEC0=1`, `MultiMedia3 Mixer TX_CODEC_DMA_TX_3=1`
  (UCM-глагол `HiFi` делает это сам). Для верхнего микрофона используйте
  `scripts/test-top-mic.sh` или `ADC2 MUX=INP3`, `ADC2_MIXER Switch=1`,
  `ADC2 Switch=1` вместо ADC1. Проверить `ls /sys/bus/soundwire/devices`:
  `sdw:2:0:0217:010a:00:4` (RX), `sdw:3:0:0217:010a:00:3` (TX). CARD-контрол
  `Headphone Jack` показывает наличие наушников, `HPH Type=2` — стерео-наушники.
- Проверка наушников: `pw-play --target=alsa_output.platform-sound.HiFi__Headphones__sink`
  (или `aplay -D hw:0,1` с маршрутами UCM/amixer) при `HPHL/HPHR Volume 20`; громкость
  sink держать низкой (~20–40%). Если playback падает с `SWR CMD error`/`read underflow`,
  проверить наличие udev-правила `92-sdw-no-pm.rules`.
- Workaround `hexagonrpcd`: смонтировать `/mnt/vendor/persist` из
  `/dev/disk/by-partlabel/persist`, поставить патченный демон с `-P`, в drop-in
  `hexagonrpcd-adsp-rootpd`/`hexagonrpcd-adsp-sensorspd` прописать
  `-R /usr/share/qcom/sm7150/Xiaomi/sweet -P /mnt/vendor/persist/sensors/registry/`
  и права на запись в `persist/sensors`; в drop-in sensorspd нужен ещё
  `wait-rootpd.conf` (`After=hexagonrpcd-adsp-rootpd.service`,
  `ExecStartPre=/bin/sleep 1`) против гонки attach. Всё это делает
  `scripts/setup-hexagonrpcd.sh`;
  проверять отсутствие `sensor_process`/`ASoC error (-16)` в `dmesg` и наличие
  карты в `/proc/asound/cards` после >100 с uptime.
- Критический баг обрывов был в `aw88261_reg_force_set()`: маски BSTCTRL передавались
  в `regmap_update_bits()` без `~`, затирая несвязанные биты. Применение upstream
  патча 6/7 (`fix incorrect masks for boost regs`) вернуло звук полной длительности.
