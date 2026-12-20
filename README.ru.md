# Xiaomi Redmi Note 10 Pro (`xiaomi-sweet`) — поддержка звука для postmarketOS / mainline Linux

[English](README.md) | Русский

Репозиторий с патчами ядра, конфигурацией ALSA UCM, overlay для упаковки и
скриптами установки/проверки, которые обеспечивают **воспроизведение звука на
динамиках** Xiaomi Redmi Note 10 Pro (SM7150, кодовое имя `sweet`) под
postmarketOS с ядром `sm7150-mainline` Linux. Конфигурация AW88263S ACF включена
как декодированная текстовая таблица регистров (`firmware/acf/`) с генератором
(`scripts/mk-acf.py`); сам бинарь вендора здесь не распространяется, подробности —
в `firmware/README.ru.md`.

## Статус (2026-12-20)

- **Звук на динамиках работает** в ALSA и PipeWire (проверено с phosh на
  postmarketOS v26.06, ядро `7.1.0-rc3-sm7150`, бэкенд PipeWire).
- Оба усилителя AW88263S подключены к одному DAI-линку `PRIMARY_MI2S_RX`.
- **Стерео подтверждено:** левый канал → верхний динамик (`0x34`), правый канал →
  нижний динамик (`0x35`). Оба усилителя работают; перестановка каналов в DTS не
  требуется.
- UCM описывает 2-канальное устройство `Speaker` (`PlaybackChannels 2`);
  аппаратная громкость усилителей зафиксирована на 340 (−5 дБ), громкость
  регулируется программно через PipeWire.
- Штатный 4-тоновый тест (ALSA 440/880, PipeWire 880/440) проходит: тоны полной
  длительности, без обрывов.
- **Suspend/resume работает:** 5/5 реальных циклов s2idle, после каждого
  пробуждения 4-тоновый тест проходит. Для этого нужны исправления из
  `suspend/`: отключено пробуждение по UART Bluetooth, `qcom_wdt` останавливает
  включённый загрузчиком watchdog на suspend, а `hexagonrpcd-adsp-sensorspd`
  перезапускается после пробуждения.
- **Шум в логах уменьшен:** применены upstream-патчи aw88261 v2 `2/7`–`5/7` (TDM,
  лог-спам, удаление fade, синхронный старт), удалены отладочные `printk` из
  `q6afe`, повторяющийся handover логируется один раз (`dev_err_once`); спам
  ретраев PLL исчез.
- **Стабильность загрузки:** 10/10 тестовых перезагрузок создали звуковую карту;
  старые сообщения `deferred probe pending` диагностированы как штатный
  `-EPROBE_DEFER`.
- **WCD9375 + SoundWire (начало Фазы 3):** в DTS подключены LPASS VA/TX/RX macro,
  `swr1`/`swr2` и WCD9375 (патчи `0013`–`0018`). Тракт захвата
  `AMIC1 → ADC1 → SoundWire TX → DEC0 → MultiMedia2` работает в ALSA и PipeWire
  (`Built-in Microphone`); проверено loopback-тоном 440 Гц с динамика
  (`scripts/test-microphone.sh`). BE `WCD Capture` использует `TX_CODEC_DMA_TX_3`.
- **Workaround краша ADSP:** из-за read-only sensor registry у `hexagonrpcd` 0.4.0
  watchdog ADSP `sensor_process` срабатывал через ~53 с после загрузки; с активным
  SoundWire карта после этого не поднималась (`failed to instantiate card -16`).
  `scripts/setup-hexagonrpcd.sh` собирает патченный демон, монтирует `persist` и
  направляет сервисы hexagonrpcd на записываемый registry; после этого крашей ADSP
  нет, карта живёт.
- Пока не реализовано: наушники 3.5 мм / WCD9375 (playback + jack detection),
  гарнитурный микрофон, earpiece/receiver, верхний/DMIC микрофон, аудио голосовых
  вызовов.

## Аппаратура / топология

- SoC: Qualcomm SM7150 (Snapdragon 732G).
- Усилители: два Awinic **AW88263S** на `i2c4`:
  - `0x34` — верхний динамик (`speaker_amp`, reset GPIO 64, IRQ 93, channel 0) → левый канал
  - `0x35` — нижний динамик (`bot_speaker_amp`, reset GPIO 72, IRQ 56, channel 1) → правый канал
- Тракт воспроизведения: `MultiMedia1` → `PRIMARY_MI2S_RX` → оба усилителя AW88263S.
- ACF-конфигурация для chip ID `0x2032`: `aw882xx_pid_2032_acf.bin` (1304 байта).
  Декодированная таблица регистров отслеживается в
  `firmware/acf/aw882xx_pid_2032_acf.txt`, а `scripts/mk-acf.py` собирает из неё
  бинарь; стоковый бинарь вендора не отслеживается git (см. `firmware/README.ru.md`).
- Кодек WCD9375 подключён в mainline DTS sweet (патчи `0015`–`0018`) по
  `swr1`/`swr2`; захват идёт через `AMIC1`/`ADC1` → `MultiMedia2` (`hw:0,1`).
  Стоковый маршрут `handset` использует `wsa_macro`/`wsa881x` по SoundWire —
  earpiece ещё предстоит разобрать в Фазе 3.

## Что исправлено

| Патч | Назначение |
|---|---|
| `patches/linux/0001-asoc-aw88261-aw88263s-and-fixes.patch` | Драйвер AW88261: матчинг `awinic,aw88263s`, смена частоты/разрядности (PLL), рабочее TLV-управление громкостью, **исправление масок boost-регистров** (главная причина обрывов звука через ~0,1 с). |
| `patches/linux/0002-asoc-q6asm-reset-and-wrap.patch` | Исправления Q6ASM из upstream: сброс `queue_ptr`/`dsp_buf`/`hw_ptr` при prepare и wrap указателя после полного круга буфера. |
| `patches/linux/0003-asoc-sm8250-set-fmt-all-codecs.patch` | Вызов `set_fmt()` для всех codec DAI в BE-линке (второму AW88263S тоже нужен согласованный формат I2S). |
| `patches/linux/0004-arm64-dts-qcom-sm7150-xiaomi-sweet-audio.patch` | DTS sweet: оба усилителя `Speaker`/`Speaker2` в `speaker_playback_dai`, ACF `firmware-name`. |
| `patches/linux/0005-arm64-dts-qcom-sm7150-xiaomi-fix-sd-cd-gpio-polarity.patch` | Исправление полярности `cd-gpios` для SD-карты sweet (не звук; для аудио-установки необязателен). |
| `patches/linux/0006-asoc-aw88261-reduce-log-spam.patch` | AW88261: Val Packett v2 `3/7` — сообщения ретраев PLL/sysst переведены на `dev_dbg`; при неудаче старта одно агрегированное `start failure`. |
| `patches/linux/0007-asoc-aw88261-add-tdm-support.patch` | AW88261: Val Packett v2 `2/7` — настройка TDM-слотов и форматов `DSP_A`/`DSP_B`. |
| `patches/linux/0008-asoc-aw88261-remove-volume-fade.patch` | AW88261: Val Packett v2 `4/7` — удалены программные fade-in/out громкости и их контролы. |
| `patches/linux/0009-asoc-aw88261-start-synchronously.patch` | AW88261: Val Packett v2 `5/7` — синхронный запуск усилителя вместо delayed work; проверено на legacy q6afe/LPASS. |
| `patches/linux/0010-asoc-q6afe-remove-debug-printks.patch` | Q6AFE: удалены оставшиеся отладочные `printk` (`DBG`, дампы клоков и SD-линий). |
| `patches/linux/0011-remoteproc-qcom-q6v5-report-repeated-handover-once.patch` | `qcom_q6v5`: повторяющееся «Handover signaled, but it already happened» логируется один раз вместо спама от очереди прерываний (из surya 0116). |
| `patches/linux/0012-watchdog-qcom-wdt-stop-boot-enabled-watchdog-on-suspend.patch` | `qcom_wdt`: останавливает/перезапускает включённый загрузчиком watchdog (`WDOG_HW_RUNNING`) на suspend; иначе bark-IRQ вызывает panic и ребут при длинном s2idle. |
| `patches/linux/0013-asoc-wcd937x-use-cansleep-for-reset-gpio.patch` | `wcd937x`: `gpiod_set_value_cansleep()` для reset GPIO (контроллер LPI GPIO может спать). |
| `patches/linux/0014-pinctrl-qcom-sm7150-lpass-lpi-fix-swr_tx_data-mux-on-gpio1.patch` | `pinctrl-sm7150-lpass-lpi`: `swr_tx_data` на `gpio1` в нужном слоте функции (иначе SoundWire TX не энумерируется). |
| `patches/linux/0015-arm64-dts-qcom-sm7150-add-lpass-macros-and-soundwire.patch` | `sm7150.dtsi`: узлы `lpass-va/tx/rx-macro` и `swr1`/`swr2` (правильные клоки, без `dcodec`, PDC wake IRQ). |
| `patches/linux/0016-arm64-dts-qcom-sm7150-fix-wcd9375-reset-pinctrl.patch` | `sm7150.dtsi`: reset-пин WCD9375 как GPIO вместо `cdc_pdm_rx`, без принудительного уровня. |
| `patches/linux/0017-arm64-dts-qcom-sm7150-xiaomi-common-pin-wcd9375-rails-to-1.8V.patch` | `sm7150-xiaomi-common.dtsi`: L10A/L15A = 1.8 В (питания WCD9375 `vdd-px`/`vdd-rxtx`/`vdd-buck`). |
| `patches/linux/0018-arm64-dts-qcom-sm7150-xiaomi-sweet-wire-up-wcd9375-microphone.patch` | DTS sweet: WCD9375/SoundWire, `MultiMedia2` + BE `WCD Capture`, маршруты микрофона, TX port mapping `<2 2 3 4>`. |

Файлы userspace:

- `ucm/Xiaomi/sweet/HiFi.conf` и `ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf` —
  конфигурация ALSA UCM2 для звуковой карты `Redmi Note 10 Pro` (2-канальный
  стерео-маршрут, аппаратная громкость 340 = −5 дБ).
- `firmware/acf/aw882xx_pid_2032_acf.txt` — декодированная таблица регистров
  AW88263S ACF (происхождение и правовые заметки — в `firmware/README.ru.md`);
  `scripts/mk-acf.py` собирает из неё бинарь.
- `suspend/91-bt-uart-no-wakeup.rules` и `suspend/50-adsp-sensorspd.sh` —
  исправления suspend/resume для SM7150/sweet (отключение пробуждения по UART
  Bluetooth, перезапуск `hexagonrpcd-adsp-sensorspd` после сна).
- `scripts/setup-hexagonrpcd.sh` + `packaging/hexagonrpcd/` — сборка патченного
  `hexagonrpcd` с записываемым sensor registry, монтирование `persist` в
  `/mnt/vendor/persist` и установка drop-in сервисов для стабильной работы
  WCD9375/SoundWire.
- `scripts/test-microphone.sh` — loopback-проверка «динамик → микрофон» через PipeWire.
- В качестве аудиосервера используется PipeWire/WirePlumber; бэкенд PulseAudio
  нужно заменить на `postmarketos-base-ui-audio-backend-pipewire` (см. ниже).

## Структура репозитория

```
.
├── AGENTS.md                  # рабочие заметки / журнал разработки
├── Makefile                   # проверка патчей и упаковки
├── patches/linux/             # патчи к sm7150-mainline/linux v7.1_rc3
├── ucm/                       # ALSA UCM2 файлы для sweet
├── suspend/                   # udev-правило и system-sleep hook для suspend/resume
├── packaging/                 # overlay pmaports, доп. APKBUILD, заметки для upstream
├── firmware/                  # декодированная таблица ACF (acf/) + README/LICENSE
├── scripts/                   # сборка/установка/тесты (на телефоне)
├── docs/                      # заметки по железу, ссылки, рабочий план
└── artifacts/                 # локальные загрузки/распаковки (gitignored)
```

Языки документации: английский (`README.md`, `docs/*.md`, `firmware/README.md`,
`packaging/README.md`) и русский (`README.ru.md`, `docs/*.ru.md`,
`firmware/README.ru.md`, `packaging/README.ru.md`).

## Установка

### Вариант A — установка из пакетов (overlay pmaports)

Для распространения другим пользователям используйте overlay в
`packaging/pmaports/`:

- пропатченный ядерный пакет `linux-postmarketos-qcom-sm7150`;
- дополнительный пакет `xiaomi-sweet-audio` с UCM-файлами; пакет собирает
  прошивку AW88263S ACF из `firmware/acf/aw882xx_pid_2032_acf.txt` и
  устанавливает её.

Интеграция в pmaports, сборка и развёртывание описаны в `packaging/README.ru.md`
(или `packaging/README.md`). Извлекать стоковый бинарь больше не требуется.

### Вариант B — ручная установка (уже установленный postmarketOS)

Предполагается работающий postmarketOS на `xiaomi-sweet` с ядром
`7.1.0-rc3-sm7150` (sm7150-mainline `linux`, тег `v7.1_rc3`).

#### 1. Переключение аудиобэкенда на PipeWire

```sh
sudo apk del postmarketos-base-ui-audio-backend-pulseaudio
sudo apk add postmarketos-base-ui-audio-backend-pipewire
# удалить override WirePlumber от PulseAudio, если он остался после удаления пакета
sudo rm -f /usr/share/wireplumber/wireplumber.conf.d/51-pulseaudio.conf
```

#### 2. Применение патчей ядра и сборка аудиомодулей

Патчи сделаны против `https://github.com/sm7150-mainline/linux`, тег `v7.1_rc3`.

```sh
git clone --depth 1 --branch v7.1_rc3 https://github.com/sm7150-mainline/linux.git linux-v7.1_rc3
KERNEL_SRC=$PWD/linux-v7.1_rc3 make check-patches
KERNEL_SRC=$PWD/linux-v7.1_rc3 make apply-patches
```

Эталонный workflow сборки (использовался на самом телефоне, `/home/user/kbuild`):

```sh
# на телефоне, внутри пропатченного дерева ядра:
cp /boot/config .config
make LLVM=1 ARCH=arm64 olddefconfig
KDIR=/home/user/kbuild ./scripts/build-modules.sh
KERNEL_RELEASE=7.1.0-rc3-sm7150 sudo ./scripts/install-modules.sh
```

`scripts/build-modules.sh` собирает модули AW88263S/WCD9375/SoundWire/LPASS-macro/
q6asm/q6afe/sm8250/remoteproc/watchdog, `dtbs` и `vmlinuz.efi` (pinctrl-фикс `0014`
встроен в ядро; `BUILD_KERNEL=0` пропускает сборку ядра при итерациях по модулям).
`scripts/install-modules.sh` делает бэкап модулей/ядра/DTB в
`/home/user/kbackup/repo-install/` и устанавливает новые.

#### 3. Установка UCM, прошивки ACF и фиксов стабильности

`install-configs.sh` собирает бинарь AW88263S ACF из отслеживаемой таблицы
регистров (`firmware/acf/aw882xx_pid_2032_acf.txt`) скриптом `scripts/mk-acf.py`
и устанавливает его вместе с UCM-файлами (Speaker + Mic) и исправлениями
suspend/resume:

```sh
sudo ./scripts/install-configs.sh
```

Затем установить патченный `hexagonrpcd` и монтирование `persist` (нужны `meson`,
`samurai`/`ninja`, `clang`, `linux-headers`; скрипт может скачать исходник коммита
`9f987970f9`):

```sh
sudo ./scripts/setup-hexagonrpcd.sh
```

Опционально: чтобы сверить собранный бинарь со стоковым из собственного ROM или
поставить внешний файл, см. `firmware/README.ru.md` и используйте
`ARTIFACTS_FW=/path/to/aw882xx_pid_2032_acf.bin sudo ./scripts/install-configs.sh`.

Устанавливаются:

- `/usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf`
- `/usr/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`
- `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
- `/usr/lib/firmware/aw88261_acf.bin` (запасное имя)
- `/etc/udev/rules.d/91-bt-uart-no-wakeup.rules`
- `/usr/lib/systemd/system-sleep/50-adsp-sensorspd.sh`

#### 4. Перезагрузка и проверка

```sh
sudo reboot
```

После входа в систему:

```sh
./scripts/test-four-tone.sh
```

Штатная проверка (**не останавливайте** сервисы PipeWire во время неё):

1. ALSA — 440 Гц через `aplay -D hw:0,0`
2. ALSA — 880 Гц через `aplay -D hw:0,0`
3. PipeWire-Pulse — 880 Гц через `paplay`
4. PipeWire-Pulse — 440 Гц через `paplay`

Тоны длительностью 2 с на тихом уровне (амплитуда 0.08, громкость усилителей
340, sink 70%). Ожидаемый результат — все четыре тона полной длительности без
обрывов. Скрипт сам определяет пользователя активной графической сессии и ждёт,
пока WirePlumber освободит PCM-устройство перед прямыми ALSA-тонами.

Проверка микрофона:

```sh
./scripts/test-microphone.sh
```

Проигрывает 2-секундный тон 440 Гц через динамик и записывает его через источник
PipeWire `Built-in Microphone` (UCM-устройство `Mic`), проверяя компоненту 440 Гц;
успешный запуск заканчивается `Microphone check OK`.

## Известные проблемы / заметки

- **Гонка LPASS при загрузке (диагностирована):** 10/10 тестовых загрузок
  создали звуковую карту. Сообщения `deferred probe pending: ... Failed to get
  clk 'core'` и `MultiMedia1: error getting cpu dai name` — это штатный
  `-EPROBE_DEFER` в ожидании `q6afecc`/`q6asmdai`. Два старых сбоя (из ~25
  записанных загрузок) были связаны с тем, что ADSP не опубликовал audio PD
  `apr_audio_svc`; перезагрузка помогает.
- **Краш ADSP `sensor_process` после загрузки (лечится workaround'ом hexagonrpcd):**
  стоковый pmOS `hexagonrpcd` 0.4.0 отдаёт read-only sensor registry, поэтому
  watchdog ADSP `sensor_process` срабатывает через ~53 с после загрузки (`USER-PD
  DOG detects stalled initialization`). Без WCD9375 это лишь перезапускало ADSP, но
  с активным SoundWire карта потом не пересоздаётся (`IRQ sync failed to resume:
  -16`, `failed to instantiate card -16`) до перезагрузки. `scripts/setup-hexagonrpcd.sh`
  ставит патченный демон с записываемым `-P` registry, монтирует `persist` и
  добавляет drop-in сервисов; проверять `dmesg` после >100 с uptime и
  `/proc/asound/cards`.
- **Шум в логах:** спам ретраев PLL подавлен патчем `0006`; остаётся только
  агрегированная строка `start failure (-N)`, если стартовая попытка
  воспроизведения без маршрута не смогла залочить PLL. Повторные handover
  логируются один раз (патч `0011`).
- **Пробуждение из сна:** с установленным udev-правилом Bluetooth больше не
  будит телефон из сна (входящие вызовы будят через модем). Патч `0012` для
  `qcom_wdt` предотвращает ребут по watchdog при длинном сне.
- **Громкость:** `Speaker`/`Speaker2 PCM Playback Volume` 0 глушит
  соответствующий усилитель; UCM фиксирует оба на 340 (−5 дБ). Громкость
  регулируется программно в PipeWire (`pactl set-sink-volume`; 50% = −18 дБ).
  Для стабильного звука оставляйте 340.
- Изменения в `/usr/lib/modules/...`, `/boot/dtbs/...`, `/usr/share/alsa/ucm2/...`
  и `/usr/lib/firmware/...` не отслеживаются `apk`; обновления пакетов могут
  перезаписать ручную установку. Для постоянной установки предпочтителен overlay
  pmaports.
- `aw882xx_pid_2032_acf.bin` не хранится в репозитории: он собирается при
  установке/сборке из отслеживаемой таблицы регистров
  `firmware/acf/aw882xx_pid_2032_acf.txt` скриптом `scripts/mk-acf.py` и
  байт-в-байт совпадает со стоковым 1304-байтным бинарём. Сам стоковый бинарь
  вендора тоже не коммитьте и не распространяйте.

## Упаковка и распространение

- `packaging/pmaports/` — overlay для pmaports: пропатченный
  `linux-postmarketos-qcom-sm7150` и доп. пакет `xiaomi-sweet-audio`.
- `packaging/upstream/` — файлы и заметки для отправки патчей в
  `sm7150-mainline/linux`, `sm7150-mainline/alsa-ucm-conf`, upstream
  `alsa-ucm-conf` и, при желании, `firmware-xiaomi-sweet`.
- `make check-acf` пересобирает бинарь ACF из текстовой таблицы (и сверяет его с
  локальным стоковым бинарём, если он есть); `make check-packaging` проверяет,
  что копии в `packaging/` совпадают с `patches/linux/`, `ucm/` и `firmware/acf/`.

## Оставшийся бэклог по звуку

- [x] Проверить стерео на обоих динамиках (top/bottom, разводка L/R)
- [x] Заменить проприетарный ACF-бинарь декодированной открытой таблицей регистров + генератором
- [ ] Наушники 3.5 мм: воспроизведение и jack detection (WCD9375/SoundWire)
- [ ] Earpiece/receiver и маршрутизация громкой связи (вероятно WSA881x + WCD9375)
- [x] Захват встроенного микрофона (AMIC1/ADC1/WCD9375/SoundWire; гарнитурный/верхний TBD)
- [ ] Верхний/DMIC микрофон и гарнитурный микрофон
- [ ] Аудио голосовых вызовов (modem + ADSP; в mainline пока не работает)
- [ ] Интеграция громкости/mute через UCM/PipeWire (аппаратные кнопки, сохранение состояния)
- [x] Стабильность suspend/resume: 5/5 реальных циклов s2idle с тестом звука после пробуждения
- [ ] Проверка регрессии Bluetooth-аудио (A2DP/HFP)
- [ ] Отправка DTS/драйверных/UCM-патчей в upstream

## Лицензия

- `patches/linux/` — **GPL-2.0-only** (производные ядра Linux, см. корневой `LICENSE`;
  авторские права/атрибуция upstream-авторов сохраняются).
- `ucm/` — **BSD-3-Clause** (см. `ucm/LICENSE`).
- `packaging/`, `scripts/`, `docs/`, `Makefile`, `README.md`, `README.ru.md`,
  `AGENTS.md` — **MIT** (см. `LICENSE-MIT`).
- `firmware/acf/` и `firmware/README*.md` — **MIT** (декодированная таблица ACF и
  документация); исходный бинарь AW88263S ACF вендора проприетарный, не хранится в
  репозитории и не лицензируется под лицензиями проекта (см. `firmware/LICENSE`
  и `firmware/README.ru.md`).

## Благодарности

Формат контейнера ACF реализован независимо на основе публично доступных
определений формата и структур из драйвера Awinic AW88395 в ядре Linux.

Ссылки на upstream:

- `sound/soc/codecs/aw88395/aw88395_lib.c`
- `sound/soc/codecs/aw88395/aw88395_lib.h`
- `sound/soc/codecs/aw88395/aw88395_data_type.h`

Указанный драйвер ядра распространяется под GPL-2.0-only. Этот проект не
копирует и не распространяет исходный код драйвера. Генератор
`scripts/mk-acf.py` — независимая реализация, использующая только стандартную
библиотеку Python.

## Ссылки / благодарности

- `sm7150-mainline/linux` (v7.1_rc3) и `sm7150-mainline/alsa-ucm-conf`
- Val Packett, серия патчей "ASoC: codecs: aw88261: fixes and cleanup" (v2 1/7–7/7)
- `woodyst/surya-pmos` — bring-up звука SM7150, патч 0005 (`sm8250: call set_fmt on every
  codec DAI`), примеры UCM/50-series
- `m0s4ik/thinksmart-view-debian` — патчи сброса/wrap Q6ASM
- Стоковый vendor-образ MIUI V14.0.8.0.TKFMIXM для компоновки железа и исходных значений регистров ACF
- Детали и ссылки на загрузки — в `docs/hardware.ru.md` и `docs/resources.ru.md`.
