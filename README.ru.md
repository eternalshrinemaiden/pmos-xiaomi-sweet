# Xiaomi Redmi Note 10 Pro (`xiaomi-sweet`) — поддержка звука для postmarketOS / mainline Linux

[English](README.md) | Русский

Репозиторий с патчами ядра, конфигурацией ALSA UCM, overlay для упаковки и
скриптами установки/проверки, которые обеспечивают **воспроизведение звука на
динамиках** Xiaomi Redmi Note 10 Pro (SM7150, кодовое имя `sweet`) под
postmarketOS с ядром `sm7150-mainline` Linux. Проприетарная прошивка AW88263S ACF
здесь не распространяется; инструкция по извлечению — в `firmware/README.ru.md`.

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
- Пока не реализовано: наушники 3.5 мм / WCD9375, встроенные микрофоны,
  гарнитурный микрофон, earpiece/receiver, аудио голосовых вызовов, стабильность
  suspend/resume.

## Аппаратура / топология

- SoC: Qualcomm SM7150 (Snapdragon 732G).
- Усилители: два Awinic **AW88263S** на `i2c4`:
  - `0x34` — верхний динамик (`speaker_amp`, reset GPIO 64, IRQ 93, channel 0) → левый канал
  - `0x35` — нижний динамик (`bot_speaker_amp`, reset GPIO 72, IRQ 56, channel 1) → правый канал
- Тракт воспроизведения: `MultiMedia1` → `PRIMARY_MI2S_RX` → оба усилителя AW88263S.
- ACF-прошивка для chip ID `0x2032`: `aw882xx_pid_2032_acf.bin` (локально
  извлечена из стокового vendor-образа MIUI V14.0.8.0.TKFMIXM; не отслеживается
  git, см. `firmware/README.ru.md`).
- Кодек WCD9375 присутствует в стоковом board DTS (наушники/микрофоны), но в
  mainline DTS sweet ещё не подключён. Стоковый маршрут `handset` использует
  `wsa_macro`/`wsa881x` по SoundWire, поэтому earpiece, вероятно, отдельный
  усилитель WSA881x.

## Что исправлено

| Патч | Назначение |
|---|---|
| `patches/linux/0001-asoc-aw88261-aw88263s-and-fixes.patch` | Драйвер AW88261: матчинг `awinic,aw88263s`, смена частоты/разрядности (PLL), рабочее TLV-управление громкостью, **исправление масок boost-регистров** (главная причина обрывов звука через ~0,1 с). |
| `patches/linux/0002-asoc-q6asm-reset-and-wrap.patch` | Исправления Q6ASM из upstream: сброс `queue_ptr`/`dsp_buf`/`hw_ptr` при prepare и wrap указателя после полного круга буфера. |
| `patches/linux/0003-asoc-sm8250-set-fmt-all-codecs.patch` | Вызов `set_fmt()` для всех codec DAI в BE-линке (второму AW88263S тоже нужен согласованный формат I2S). |
| `patches/linux/0004-arm64-dts-qcom-sm7150-xiaomi-sweet-audio.patch` | DTS sweet: оба усилителя `Speaker`/`Speaker2` в `speaker_playback_dai`, ACF `firmware-name`. |
| `patches/linux/0005-arm64-dts-qcom-sm7150-xiaomi-fix-sd-cd-gpio-polarity.patch` | Исправление полярности `cd-gpios` для SD-карты sweet (не звук; для аудио-установки необязателен). |

Файлы userspace:

- `ucm/Xiaomi/sweet/HiFi.conf` и `ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf` —
  конфигурация ALSA UCM2 для звуковой карты `Redmi Note 10 Pro` (2-канальный
  стерео-маршрут, аппаратная громкость 340 = −5 дБ).
- `firmware/README.ru.md` — правовые заметки и инструкция по извлечению прошивки
  AW88263S ACF из собственного стокового ROM MIUI (бинарь в gitignore, не
  распространяется).
- В качестве аудиосервера используется PipeWire/WirePlumber; бэкенд PulseAudio
  нужно заменить на `postmarketos-base-ui-audio-backend-pipewire` (см. ниже).

## Структура репозитория

```
.
├── AGENTS.md                  # рабочие заметки / журнал разработки
├── Makefile                   # проверка патчей и упаковки
├── patches/linux/             # патчи к sm7150-mainline/linux v7.1_rc3
├── ucm/                       # ALSA UCM2 файлы для sweet
├── packaging/                 # overlay pmaports, доп. APKBUILD, заметки для upstream
├── firmware/                  # README/LICENSE для нераспространяемого ACF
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
- дополнительный пакет `xiaomi-sweet-audio` с UCM-файлами и помощником
  `xiaomi-sweet-install-acf` для прошивки.

Интеграция в pmaports, сборка и развёртывание описаны в `packaging/README.ru.md`
(или `packaging/README.md`). ACF-бинарь по-прежнему должен извлечь из стокового
ROM каждый пользователь сам (либо это решается отдельным репозиторием прошивок).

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

`scripts/build-modules.sh` собирает `snd-soc-aw88261.ko`, `q6asm.ko`,
`q6asm-dai.ko`, `snd-soc-sm8250.ko` и `dtbs`; `scripts/install-modules.sh` делает
бэкап оригинальных модулей и DTB в `/home/user/kbackup/repo-install/` и
устанавливает новые.

#### 3. Извлечение прошивки и установка UCM

ACF-бинарь в репозиторий не входит. Извлеките его из собственного стокового ROM
(правовые заметки и шаги — в `firmware/README.ru.md`):

```sh
./scripts/extract-stock-audio.sh /path/to/sweet_global_images_V14.0.8.0.TKFMIXM_*.tgz artifacts/stock-extract
mkdir -p artifacts/firmware
cp artifacts/stock-extract/vendor-audio/firmware/awinic/aw882xx_pid_2032_acf.bin artifacts/firmware/
sudo ./scripts/install-configs.sh
```

`install-configs.sh` также принимает путь к бинарю явно:
`ARTIFACTS_FW=/path/to/aw882xx_pid_2032_acf.bin sudo ./scripts/install-configs.sh`.

Устанавливаются:

- `/usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf`
- `/usr/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`
- `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
- `/usr/lib/firmware/aw88261_acf.bin` (запасное имя)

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
обрывов. Для прямого ALSA подождите ~6 с после воспроизведения, чтобы WirePlumber
усыпил простаивающий sink и освободил PCM-устройство.

## Известные проблемы / заметки

- **Гонка LPASS при загрузке:** иногда звуковая карта не создаётся
  (`qcom-sm7150-lpass-lpi-pinctrl: Failed to get clk 'core'` или
  `MultiMedia1: error getting cpu dai name`). Обычно лечится перезагрузкой; см.
  патч surya `0032 drop unimplemented LPASS dcodec` как возможное постоянное
  решение.
- **Шумные ретраи PLL** в dmesg до появления I2S-клока; на воспроизведение не
  влияют.
- **Громкость:** `Speaker`/`Speaker2 PCM Playback Volume` 0 глушит
  соответствующий усилитель; UCM фиксирует оба на 340 (−5 дБ). Громкость
  регулируется программно в PipeWire (`pactl set-sink-volume`; 50% = −18 дБ).
  Для стабильного звука оставляйте 340.
- Изменения в `/usr/lib/modules/...`, `/boot/dtbs/...`, `/usr/share/alsa/ucm2/...`
  и `/usr/lib/firmware/...` не отслеживаются `apk`; обновления пакетов могут
  перезаписать ручную установку. Для постоянной установки предпочтителен overlay
  pmaports.
- `aw882xx_pid_2032_acf.bin` — проприетарный бинарь вендора из стокового MIUI,
  он в gitignore и не входит в репозиторий; не коммитьте и не распространяйте его.

## Упаковка и распространение

- `packaging/pmaports/` — overlay для pmaports: пропатченный
  `linux-postmarketos-qcom-sm7150` и доп. пакет `xiaomi-sweet-audio`.
- `packaging/upstream/` — файлы и заметки для отправки патчей в
  `sm7150-mainline/linux`, `sm7150-mainline/alsa-ucm-conf`, upstream
  `alsa-ucm-conf` и, при желании, `firmware-xiaomi-sweet`.
- `make check-packaging` проверяет, что копии в `packaging/` совпадают с
  `patches/linux/` и `ucm/`.

## Оставшийся бэклог по звуку

- [x] Проверить стерео на обоих динамиках (top/bottom, разводка L/R)
- [ ] Наушники 3.5 мм: воспроизведение и jack detection (WCD9375/SoundWire)
- [ ] Earpiece/receiver и маршрутизация громкой связи (вероятно WSA881x + WCD9375)
- [ ] Захват встроенными микрофонами (WCD9375/DMIC)
- [ ] Микрофон гарнитуры
- [ ] Аудио голосовых вызовов (modem + ADSP; в mainline пока не работает)
- [ ] Интеграция громкости/mute через UCM/PipeWire (аппаратные кнопки, сохранение состояния)
- [ ] Стабильность suspend/resume без крашей ADSP
- [ ] Проверка регрессии Bluetooth-аудио (A2DP/HFP)
- [ ] Отправка DTS/драйверных/UCM-патчей в upstream

## Лицензия

- `patches/linux/` — **GPL-2.0-only** (производные ядра Linux, см. корневой `LICENSE`;
  авторские права/атрибуция upstream-авторов сохраняются).
- `ucm/` — **BSD-3-Clause** (см. `ucm/LICENSE`).
- `packaging/`, `scripts/`, `docs/`, `Makefile`, `README.md`, `README.ru.md`,
  `AGENTS.md` — **MIT** (см. `LICENSE-MIT`).
- `firmware/` — только документация; бинарь AW88263S ACF проприетарный, не входит
  в репозиторий и не лицензируется под лицензиями проекта (см. `firmware/LICENSE`
  и `firmware/README.ru.md`).

## Ссылки / благодарности

- `sm7150-mainline/linux` (v7.1_rc3) и `sm7150-mainline/alsa-ucm-conf`
- Val Packett, серия патчей "ASoC: codecs: aw88261: fixes and cleanup" (v2 1/7–7/7)
- `woodyst/surya-pmos` — bring-up звука SM7150, патч 0005 (`sm8250: call set_fmt on every
  codec DAI`), примеры UCM/50-series
- `m0s4ik/thinksmart-view-debian` — патчи сброса/wrap Q6ASM
- Стоковый vendor-образ MIUI V14.0.8.0.TKFMIXM для компоновки железа и прошивки ACF
- Детали и ссылки на загрузки — в `docs/hardware.ru.md` и `docs/resources.ru.md`.
