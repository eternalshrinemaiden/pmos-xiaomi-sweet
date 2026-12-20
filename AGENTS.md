Это файл для тебя, агент. Оставляй здесь заметки на будущее или другую информацию. Не изменяй эту строку.

# План: поддержка звука на xiaomi-sweet (postmarketOS)

## Цель
- Полная базовая поддержка звука на Xiaomi Redmi Note 10 Pro (sweet, SM7150).
- Текущий приоритет: вывод звука на основной динамик — **базово работает**, нужно довести громкость/UCM/стерео.
- Остальные базовые функции звука — в бэклоге ниже.

## Репозиторий (структура)
- `patches/linux/` — патчи к ядру v7.1_rc3: `0001` aw88261/aw88263s+PLL+volume+маски, `0002` q6asm reset/wrap, `0003` sm8250 set_fmt для всех codec DAI, `0004` DTS sweet (два усилителя + ACF firmware-name).
- `ucm/` — `Xiaomi/sweet/HiFi.conf` и `conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`.
- `firmware/` — README/LICENSE, декодированная таблица регистров `firmware/acf/aw882xx_pid_2032_acf.txt` (open source, генерирует бинарь `scripts/mk-acf.py`); сам стоковый `aw882xx_pid_2032_acf.bin` в git не входит, локально лежит в `artifacts/firmware/` и добавлен в `.gitignore`.
- `scripts/` — `build-modules.sh`, `install-modules.sh`, `install-configs.sh`, `test-four-tone.sh`, `extract-stock-audio.sh`.
- `docs/` — `hardware.md`, `resources.md` (ссылки на сток и upstream).
- `artifacts/` — локальные крупные файлы (образы, ROM, распакованные `miui/`, `work/`, исходники); в git не входят.
- В корне `sources/linux-v7.1_rc3` больше нет: исходник ядра теперь в `artifacts/sources/linux-v7.1_rc3`.

## Статус на 2026-12-19 (прогресс)
- **Звук работает!** Пользователь подтвердил: в GNOME музыка играет (PipeWire), тестовые тоны слышны полной длительности.
- Найдены и исправлены причины молчания/обрывов:
  1. Драйвер `sound/soc/codecs/aw88261.c` не матчил compatible `awinic,aw88263s` (был только `awinic,aw88261`). Добавлены `awinic,aw88263s` в of_match_table и i2c_device_id.
  2. Применён upstream-патч Val Packett v2 1/7 `ASoC: codecs: aw88261: support changing sample rate and bit width` — set_fmt/hw_params и настройка PLL под 16/24/32 бита и частоту.
  3. Применён upstream-патч v2 7/7 `make volume control usable` — TLV-громкость `Speaker/Speaker2 PCM Playback Volume` 0..360 (−90..0 дБ), управление по регистру SYSCTRL2.
  4. **Главная причина обрывов звука ~0.1 с**: upstream-патч v2 6/7 `fix incorrect masks for boost regs` — в `aw88261_reg_force_set()` маски boost-регистров передавались в `regmap_update_bits()` без `~`, затирая биты BSTCTRL*. После фикса тон звучит полную длительность.
  5. Применён патч от surya (woodyst/surya-pmos 0005): `ASoC: qcom: sm8250: call set_fmt() on every codec DAI in a BE link` — чтобы второй усилитель (`Speaker2`) тоже получал формат.
  6. `q6asm.c`/`q6asm-dai.c`: применены upstream-фиксы `54e89fab723d` (сброс queue_ptr/dsp_buf/hw_ptr при prepare; дополнительно сброс и в early-return `q6asm_map_memory_regions`) и `222d04cf55bc` (wrap hw_ptr на полный круг). Собраны чистые модули без отладочных printk.
  7. В DAI-link `speaker_playback_dai` подключены оба усилителя: `speaker_amp` (0x34, канал 0, `Speaker`) и `bot_speaker_amp` (0x35, канал 1, `Speaker2`), `firmware-name = "qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin"`; ACF-файл также продублирован как `/usr/lib/firmware/aw88261_acf.bin`.
- **Аудиосервер переключён с PulseAudio на PipeWire**:
  - установлен `postmarketos-base-ui-audio-backend-pipewire` (`pipewire`, `pipewire-pulse`, `pipewire-pulse-systemd`, `wireplumber`), удалён `postmarketos-base-ui-audio-backend-pulseaudio` и `pulseaudio-wireplumber` (файл `51-pulseaudio.conf` убран);
  - WirePlumber использует `51-qcom.conf` (S16LE/48k/period-size 4096/period-num 6);
  - UCM: `/usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf` + `conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf` (verb HiFi, Speaker, `PRI_MI2S_RX Audio Mixer MultiMedia1 1`, cset громкости Speaker/Speaker2 = 340 (−5 дБ)). WirePlumber видит sink `alsa_output.platform-sound.HiFi__Speaker__sink`.
- Сборка идёт нативно на телефоне в `/home/user/kbuild` (Alpine clang 22.1.3, LLVM=1; `KBUILD_MODPOST_WARN=1 make ... <module>.ko`, `make ... dtbs`). Установлены вручную:
  - `/usr/lib/modules/7.1.0-rc3-sm7150/kernel/sound/soc/codecs/snd-soc-aw88261.ko.zst`
  - `/usr/lib/modules/7.1.0-rc3-sm7150/kernel/sound/soc/qcom/qdsp6/q6asm.ko.zst`, `q6asm-dai.ko.zst`
  - `/usr/lib/modules/7.1.0-rc3-sm7150/kernel/sound/soc/qcom/snd-soc-sm8250.ko.zst`
  - `/boot/dtbs/qcom/sm7150-xiaomi-sweet.dtb`
  - бэкапы оригиналов: `/home/user/kbackup/` (в т.ч. `q6asm/`), `/home/user/51-pulseaudio.conf.bak`.
- Остаточные пользовательские файлы от PulseAudio (`/etc/pulse/default.pa.d/90-sweet-alsa-card.pa`, правила `PULSE_IGNORE` в `/etc/udev/rules.d/90-pulseaudio-sweet.rules`) больше не используются PipeWire; можно удалить при желании.
- SD-карта (2026-12-19): в mainline `sm7150-xiaomi-common.dtsi` у `&sdhc_2` был неверный `cd-gpios = <&tlmm 69 GPIO_ACTIVE_LOW>`; по стоковому DTS полярность ACTIVE_HIGH. Исправлено патчем `patches/linux/0005-...`, DTB пересобран и установлен; карта определяется как `mmcblk2p1` (exFAT, LABEL=android), автомонтируется udisks в `/run/media/user/android`. Бэкап DTB: `/home/user/kbackup/sm7150-xiaomi-sweet.dtb.pre-cd-fix`.
- Phosh/greetd (2026-12-19): greeter под пользователем `greetd` (uid 114) запускал `udiskie.service` и монтировал вставленную SD-карту в `/run/media/greetd/android` (недоступно пользователю `user`). В phosh карта была «не видна». Замаскирован udiskie для greetd: `/var/lib/greetd/.config/systemd/user/udiskie.service -> /dev/null` и `/var/lib/greetd/.config/autostart/udiskie.desktop` (`Hidden=true`); размонтировано через udisks и смонтировано пользователем в `/run/media/user/android`. У `user` при этом работают два udiskie (user unit + XDG autostart) — безвредно, но стоит иметь в виду.
- Замечено: при перезагрузке иногда (гонка LPASS) звуковая карта не создаётся (`qcom-sm7150-lpass-lpi-pinctrl: Failed to get clk 'core'` / `MultiMedia1: error getting cpu dai name`) — лечится перезагрузкой. См. surya patch `0032 drop unimplemented LPASS dcodec` как возможное постоянное решение.
- В логах при старте усилителей бывают ретраи `check pll lock fail` до появления I2S; это шумно, но звук работает. Патчи Val Packett v2 2–5/7 (TDM, лог-спам, fade, sync start) пока не применены; с 5/7 (`remove async start`) осторожно — на legacy q6afe старт может оказаться раньше I2S-клока.

## Стандартная проверка звука
Использовать **только** 4-тоновую последовательность (тоны по 2 с, тихо: усилители 330 ≈ −7.5 дБ, громкость sink 90%):
1. ALSA — 440 Гц (низкий), через `aplay -D hw:0,0`;
2. ALSA — 880 Гц (высокий), через `aplay -D hw:0,0`;
3. PipeWire-Pulse — 880 Гц (высокий), через `paplay`;
4. PipeWire-Pulse — 440 Гц (низкий), через `paplay`.
- **НЕ останавливать `pipewire`/`pipewire-pulse`/`wireplumber` во время тестов** — иначе GNOME Shell теряет gvc и слайдер громкости пропадает до перелогина. Для прямого ALSA подождать idle-suspend WirePlumber (~6 с) и играть на `hw:0,0` без остановки сервисов.
- Для объективной проверки длительности на ПК есть скрипты в `/tmp/kilo/` (`record_detect.py`/`record_timeline.py` записывают микрофон ПК target 3396 во время SSH-команды и считают компоненту 440/880 Гц). `/tmp` может очиститься — при необходимости пересоздать.

## Известные факты (2026-12-19)
- Устройство: xiaomi-sweet, SM7150, postmarketOS v26.06, systemd, GNOME Mobile, ядро 7.1.0-rc3-sm7150 (Alpine clang 22.1.3, LTO thin, без CONFIG_MODVERSIONS).
- Доступ: SSH, USB-сеть; на ПК есть хелперы `/tmp/kilo/ssh_run.py` (pty+пароль) и `/tmp/kilo/upload.py` (загрузка файлов через SSH askpass).
- DTS `sm7150-mainline/linux`: `arch/arm64/boot/dts/qcom/sm7150-xiaomi-sweet.dts`.
  - Карта `sound`: `compatible = "qcom,sm8250-sndcard"`, `model = "Redmi Note 10 Pro"`.
  - DAI-link: `MultiMedia1` (q6asmdai) и `speaker_playback_dai` (`PRIMARY_MI2S_RX` -> `speaker_amp`, `bot_speaker_amp`).
  - Усилители: два `awinic,aw88263s` на `i2c4`: `0x34` top speaker (`speaker_amp`, reset GPIO 64, irq 93, channel 0), `0x35` bottom speaker (`bot_speaker_amp`, reset GPIO 72, irq 56, channel 1). В стоковом DTS подписаны TOP/BOT Smart PA.
  - Прошивки: `qcom/sm7150/xiaomi/sweet/adsp.mbn`, `cdsp.mbn`, `modem.mbn`, `venus.mbn`.
- Аудио-кодек WCD9375 присутствует в стоковом DTS (`wcd937x_codec`), но в mainline DTS sweet узлов WCD937x/SoundWire/MI2S для микрофона/наушников пока нет.
- В mainline есть `q6asm`/`q6afe`/`q6routing`, драйвер `aw88261` (теперь с aw88263s, PLL, TLV-громкостью и фиксом масок), драйвер `wcd937x` (SoundWire).
- ADSP/CDSP/modem remoteprocs в состоянии `running`; ядро загружает `qcom_pd_mapper` (7.1), pd-mapper service не нужен.
- Ранее уже сделано (не связано со звуком): пропатченный ModemManager (dual-SIM баг, бэкап `/home/user/mm-backup/ModemManager.orig`), установлен mihomo с TUN VPN.

## Следующие шаги по динамику
- Проверить стерео: оба динамика (top 0x34 / bottom 0x35) реально звучат, каналы не перепутаны.
- Громкость: сейчас PipeWire регулирует программно, аппаратный уровень задаётся UCM `cset` (340). Проверить/сделать удобное управление (кнопки, сохранение, безопасный максимум), при желании прокинуть `PlaybackVolume` в UCM/PipeWire для обоих усилителей.
- Убрать/уменьшить ретраи PLL: рассмотреть upstream v2 2–5/7 с проверкой порядка старта усилителя и I2S-клона на legacy q6afe.
- Убрать гонку отсутствия звуковой карты при загрузке (см. surya patch 0032 / LPASS dcodec / clk core).
- Оформить патчи (aw88261, sm8250, q6asm, DTS, firmware ACF, UCM) в файлы/репозиторий.

## Бэклог: остальные базовые функции звука
- [~] Speaker playback (основной динамик) — работает в ALSA и GNOME/PipeWire; проверить оба динамика/стерео и громкость.
- [ ] Второй динамик/стерео (подключён `Speaker2`; проверить, что оба реально звучат).
- [ ] Наушники 3.5 мм: воспроизведение (WCD9375 + SoundWire), jack detection, авто-переключение Speaker/Headphones.
- [ ] Earpiece/receiver: воспроизведение в разговорном динамике (профиль Receiver у AW88263S? проверить маршрут).
- [ ] Микрофоны устройства (нижний/верхний) через WCD9375/DMIC — захват звука, запись.
- [ ] Микрофон гарнитуры (headset mic) и гарнитурный jack.
- [ ] Голосовой вызов: uplink/downlink аудио через modem+ADSP (в mainline не работает).
- [ ] Управление громкостью/мьютом (микшер, аппаратные кнопки, сохранение состояния).
- [ ] PipeWire/WirePlumber профили, default sink/source, UCM-интеграция.
- [ ] Suspend/resume без появления/пропадания звука и без крашей ADSP.
- [ ] Регрессия Bluetooth-аудио (A2DP/HFP через BlueZ/PipeWire).
- [ ] Опционально: FM-радио (аппаратно есть), внешние USB-аудиоустройства.
- [ ] Оформление патчей: DTS/драйвер/ACF-firmware/UCM в sm7150-mainline и upstream (по возможности).

## Необходимые инструменты и файлы

### На ПК
- `pmbootstrap` 3.13.0, `envkernel.sh`, git.
- Исходники `sm7150-mainline/linux` (тег `v7.1_rc3`), `alsa-ucm-conf` (ветки master и wcd), `firmware-xiaomi-sweet` — лежат в `artifacts/sources/` и `artifacts/downloads/`.
- Кросс-компилятор aarch64 на ПК отсутствует; сборка идёт нативно на телефоне (clang 22.1.3, lld, make, bison, flex, bc, perl, openssl-dev, elfutils-dev, zstd, kmod, pahole, xz, cpio, dtc; установлены виртуальным пакетом `.kbuild`).
- `fastboot`/`adb`, `simg2img`, `lpunpack`, `7z`, `dtc` на ПК для распаковки стокового ROM.
- Микрофон ПК (PipeWire target `3396` на этом ПК) и `pw-record`/`pw-cat` для объективной записи звука с телефона.

### На телефоне
- PipeWire-бэкенд (`pipewire`, `pipewire-pulse`, `wireplumber`), `alsa-utils` (`aplay`, `arecord`, `amixer`, `alsamixer`, `speaker-test`, `alsaucm`, `alsactl`), `alsa-ucm-conf-qcom-sm7150`.
- `dmesg`, `journalctl`, `debugfs`/`/sys/kernel/debug/regmap`, `/sys/class/remoteproc/*/state`.
- Сборка: `/home/user/kbuild` (исходник + `.config` из `/boot/config`), бэкапы `/home/user/kbackup`.

### Файлы/исходники
- Стоковый MIUI fastboot ROM (MD5 проверен) — `artifacts/stock/`, распакован в `artifacts/stock/miui/` и `artifacts/work/`.
- Стоковые `/vendor`-конфиги и модули: `artifacts/work/vendor-audio/`.
- Стоковый DTBO/DTS: `artifacts/work/stock-dts/dtbo_19_00000000.dts`, `artifacts/work/stock-boot/`.
- Mainline UCM: `artifacts/sources/ucm-wcd/`, `artifacts/sources/ucm-master/`.
- Firmware sweet: `artifacts/sources/firmware-sweet/`.
- Репозиторий surya-pmos (рабочие патчи и опыт по SM7150/аудио): https://github.com/woodyst/surya-pmos (клонирован в `/tmp/kilo/surya-pmos`).
- Стоковое ядро sweet (для сверки): `artifacts/downloads/stock-kernel-sweet/`, https://github.com/MiCode/Xiaomi_Kernel_OpenSource ветка `sweet-r-oss`.

## Полезные команды/заметки по отладке
- Регистры усилителя: `sudo mount -t debugfs none /sys/kernel/debug; sudo cat /sys/kernel/debug/regmap/4-0034/registers` (при работе: SYSCTRL 0x04 = 0x3440, SYSST 0x02 = 0x0111, SYSCTRL2 0x05 = 0x044c при громкости 330; HTMUTE/ULS_HMUTE/PWDN/AMPPD = 0).
- Громкость: `amixer -c 0 cset name='Speaker PCM Playback Volume' 330` и `Speaker2 ... 330` (0 = −90 дБ mute, 360 = 0 дБ; тесты на 200–330).
- Проверка запуска усилителей: `sudo journalctl -k -o short-unix | grep -iE 'aw88261|q6afe_i2s|q6asm'`.
- PipeWire: `wpctl status`, `pactl list sinks short`, `pw-top`; сервисы `pipewire`, `pipewire-pulse`, `wireplumber` (user).

## Риски/заметки
- Изменения ядра/DT могут ломать загрузку: всегда делать бэкап boot/EFI и иметь доступ к fastboot/SSH для отката (бэкапы в `/home/user/kbackup`).
- На телефоне `/boot` — vfat ESP с systemd-boot; DTB устанавливается в `/boot/dtbs/qcom/sm7150-xiaomi-sweet.dtb`, модули — в `/usr/lib/modules/...`.
- Модули собраны с тем же vermagic `7.1.0-rc3-sm7150 SMP preempt mod_unload aarch64`; CONFIG_MODVERSIONS отключён.
- Изменения в `/usr/sbin/ModemManager`, модулях ядра и `/boot/dtbs/...` не отслеживаются apk — при обновлении пакетов затрутся.
- Строка 1 этого файла должна остаться без изменений.

## 2026-12-19: переход на phosh и восстановление сети
- При удалении `postmarketos-ui-gnome-mobile ...` (`apk del`) был автоматически удалён `networkmanager` и `networkmanager-wifi`; Wi-Fi пропал, mihomo TUN остался без upstream (`Auto detect interface ... get empty name`), из-за чего `apk add postmarketos-ui-phosh` падал с `Connection reset by peer`.
- Восстановлено: установлены `networkmanager`, `networkmanager-wifi`, `networkmanager-cli`; Wi-Fi `Xiaomi_52E3` подключён через NM; в профиле отключён powersave (`nmcli connection modify Xiaomi_52E3 wifi.powersave 2`), с ним apk-загрузки зависали.
- Установлен `postmarketos-ui-phosh` (256 пакетов, мир: 1265 пакетов); display-manager теперь `/usr/lib/systemd/system/greetd.service`, для входа в phosh нужен перезапуск. При установке apk поставил `postmarketos-base-ui-networkmanager` (и `networkmanager-dnsmasq`), nftables, chrony, dbus и т.п.; `mihomo` запущен заново и работает через wlan0, `/etc/resolv.conf` возвращён на `127.0.0.1` (бэкап `/tmp/resolv.conf.mihomo.bak`).
- Настройки звука (UCM, модули, DTB) после установки на месте; mkinitfs/boot-deploy перегенерировал initramfs (добавлен plymouth), DTB не тронут.
- Мир (`/etc/apk/world`) сейчас содержит `postmarketos-base-ui-wifi-wpa_supplicant` и `postmarketos-ui-phosh`, но не `networkmanager` явно — если снова делать `apk del`/аудит, проследить, чтобы NM не удалился.

## 2026-12-20: план работ и Фаза 1 (стерео/каналы/UCM) выполнена
- Развёрнутый план сохранён в `docs/plan.md` (фазы 1–5, критерии, риски).
- **Разводка стерео подтверждена** (на слух пользователем + записью микрофона ПК):
  LEFT → верхний динамик (`Speaker`, AW88263S 0x34, `audio-channel = <0>`),
  RIGHT → нижний динамик (`Speaker2`, 0x35, `audio-channel = <1>`). Оба усилителя
  работают; менять DTS/`audio-channel` не нужно.
- **Громкость усилителей**: `Speaker`/`Speaker2 PCM Playback Volume` 0 действительно
  глушит соответствующий усилитель, 340 — стабильный рабочий уровень. При 250 в
  тестах звук был нестабильным/слишком тихим (обрывы в записи); UCM оставляет 340,
  громкость регулируется софтом PipeWire (`pactl set-sink-volume`, 50% = −18 дБ).
- **UCM обновлён**: в `ucm/Xiaomi/sweet/HiFi.conf` добавлены `PlaybackChannels 2` и
  комментарий с разводкой; установлен на телефон, бэкап
  `/home/user/kbackup/HiFi.conf.pre-20261220`. Takes effect после reload WirePlumber
  или перезагрузки (сейчас sink уже 2ch).
- **Штатный 4-тоновый тест** `scripts/test-four-tone.sh` сделан тише (амплитуда 0.08,
  усилители 340, sink 70%) и прогнан: ALSA 440 → ALSA 880 → PipeWire 880 → PipeWire 440,
  все тона ~2 с полностью, без обрывов.
- Для тестов использовалась также мелодия `artifacts/bad_apple.mid` (56 нот, ~8 с):
  рендер в WAV скриптом `/tmp/kilo/midi_to_wav.py` (может очиститься), файлы на
  телефоне `/tmp/melody_*.wav`. Полезно для проверки непрерывности и стерео.
- Стоковый факт для Фазы 3: в стоковом DTS есть `wsa_macro` + `wsa881x` (SoundWire),
  а путь `handset` в `mixer_paths_wcd9375.xml` использует `WSA_CDC_DMA_RX_0`/`SpkrLeft`/
  `EAR SPKR PA Gain` — earpiece, вероятно, отдельный WSA881x, а не AW88263S.
- Следующее: Фаза 2 (`docs/plan.md`) — статистика загрузок/гонка LPASS, suspend/resume,
  шум PLL; затем Фаза 3 (WCD9375).

## 2026-12-20: упаковка для распространения и русские переводы
- Добавлен `packaging/pmaports/` — overlay для pmaports: пропатченный
  `device/community/linux-postmarketos-qcom-sm7150` (APKBUILD с 0001–0004,
  `pkgrel=2`, config и патчи) и пакет `device/community/xiaomi-sweet-audio`
  (UCM-файлы + `xiaomi-sweet-install-acf`, post_install напоминает про ACF).
- `packaging/pmaports/apply-to-pmaports.sh` копирует overlay в checkout pmaports
  (существующий kernel APKBUILD бэкапится). `make check-packaging` проверяет
  синхронность копий с `patches/linux/` и `ucm/`.
- Добавлены заметки `packaging/upstream/` (linux, alsa-ucm-conf,
  firmware-xiaomi-sweet) на английском и русском.
- README и документация: `README.ru.md`, `docs/hardware.ru.md`,
  `docs/resources.ru.md`, `firmware/README.ru.md`, `packaging/README.ru.md`;
  в английские документы добавлены ссылки на русские версии; README обновлён
  под статус Phase 1 и упаковку.
- Замечание: локальный `artifacts/sources/linux-v7.1_rc3` уже с применёнными
  патчами, поэтому `make check-patches` на нём падает; для проверки нужен чистый
  `git clone` тега `v7.1_rc3`. `git apply -R --check` на локальном дереве проходит.

## 2026-12-20: ACF-бинарь декодирован и заменён открытой таблицей регистров

- `artifacts/firmware/aw882xx_pid_2032_acf.bin` (1304 байта) — это не исполняемый код,
  а контейнер ACF (формат `aw88395_lib.c`): внешний `aw_cfg_hdr` (80 байт: id
  `0x0a15f908`, project `A2032`, custom `XiaoMiKliu`, version `01 00 00 00`,
  hdr_version 1), таблица из 4 DDE (`aw_cfg_dde`, по 64 байта: type=2 DEFAULT,
  dev_name `aw882xx`, bus/addr `0xffff`, channel 0/1, profile 0/10, data_type=4
  HDR_REG, size, offset, crc8) и 4 секции `register bin` (заголовок 60 байт + u32
  count + пары u16 reg/value; CRC8 poly 0x8c LSB-first в DDE, 32-bit check_sum
  суммы байт секции с offset 4 в заголовке секции; ui_ver у секций 0x0408, 0x0801,
  0x0408, 0x0902). Профили: 0=Music, 10=Receiver; channel 0=верхний (0x34),
  channel 1=нижний (0x35); 45/44 регистров. Регистры 0x69–0x6c без имён в aw88261.h.
- Добавлен `firmware/acf/aw882xx_pid_2032_acf.txt` с человекочитаемой таблицей
  (пары reg/value, имена из aw88261.h, комментарии) и `scripts/mk-acf.py` (Python 3
  stdlib), собирающий бинарь байт-в-байт (проверено `cmp` и `--verify`).
- `scripts/install-configs.sh` теперь по умолчанию генерирует ACF из таблицы
  (`ARTIFACTS_FW=...` остаётся как override для стокового/внешнего файла).
- Пакет `xiaomi-sweet-audio` в `packaging/pmaports` больше не ставит помощник
  `xiaomi-sweet-install-acf`: он копирует таблицу и генератор, собирает бинарь в
  `build()` (`makedepends="python3"`, `pkgrel=1`) и ставит его сразу в
  `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin` и
  `/usr/lib/firmware/aw88261_acf.bin`.
- Makefile: `make acf` (в `artifacts/firmware/`), `make check-acf` (сверка с
  локальным стоковым блобом), `check-packaging` также сверяет `firmware/acf/` и
  `scripts/mk-acf.py` с копиями в пакете.
- Важно: это НЕ юридический clean-room — таблица является прямой транскрипцией
  функциональных данных стокового ACF; в README/LICENSE это явно указано. Сам
  стоковый бинарь по-прежнему не коммитим и не распространяем; сгенерированный
  бинарь байт-в-байт совпадает со стоковым, поэтому в git его тоже не добавляем.
- Документация обновлена: `README*.md`, `firmware/README*.md`, `firmware/LICENSE`,
  `docs/hardware*.md`, `docs/plan.md`, `packaging/README*.md`,
  `packaging/upstream/firmware-xiaomi-sweet/README*.md`,
  `packaging/upstream/linux/README*.md`.
- Уточнены формулировки после независимого ревью: ACF — контейнер конфигурационных
  данных (не исполняемая прошивка; у AW88263S нет программируемого DSP), добавлено
  явное указание, что `mk-acf.py` — независимая реализация по формату из GPL-2.0
  драйвера ядра (`aw88395_lib.c`/`aw88261.h`), проект не заявляет о разрешении
  или одобрении Xiaomi/Awinic.
- По итогам второго ревью добавлены разделы Acknowledgements/Благодарности со
  ссылками на GPL-2.0-only драйвер `aw88395` и оговоркой, что `mk-acf.py` — его
  независимая реализация без копирования кода; ожидаемые размер (1304) и SHA-512
  стокового/сгенерированного бинаря зафиксированы в `firmware/README*.md` и
  проверяются `make check-acf` (сам бинарь в репозитории не хранится).
- Проверено на телефоне (2026-12-20, SSH через USB): `make check-acf` проходит без
  стокового блоба (только SHA-512); удалены оба установленных firmware-файла и
  запущен `sudo ./scripts/install-configs.sh` — сгенерированы из
  `firmware/acf/aw882xx_pid_2032_acf.txt`, SHA-512 `8d18fbc6…bb299e`, `cmp` с
  бэкапом стокового бинаря совпал (`/home/user/kbackup/acf-test/`). Имитация
  `build()` пакета на телефоне дала тот же бинарь; `sha512sums` APKBUILD сходятся.
  Штатный 4-тоновый тест (`scripts/test-four-tone.sh`) при записи микрофоном ПК
  (target 55) дал 4 тона по ~1.9–2.1 с: ALSA 440 (9.05–10.92), ALSA 880
  (12.30–14.33), PW-Pulse 880 (15.60–17.67), PW-Pulse 440 (18.78–20.75).
- Найден и исправлен баг: у всех shell-скриптов в `scripts/` не было shebang,
  из-за чего `sudo ./scripts/install-configs.sh` (и Makefile-цели) падали с
  `Exec format error`. Добавлен `#!/bin/sh` в `build-modules.sh`,
  `extract-stock-audio.sh`, `install-configs.sh`, `install-modules.sh`,
  `test-four-tone.sh`.
- Перезагрузку для проверки cold-boot не делали (файл байт-в-байт совпадает со
  стоковым, на диске установлен). Тестовый снимок репозитория на телефоне:
  `/home/user/pmos-xiaomi-sweet`.

## 2026-12-20: Фаза 2 выполнена (загрузка, suspend/resume, лог-спам, патчи 0006–0012)

- **Статистика загрузок: 10/10** успешных (карта `Redmi Note 10 Pro` создаётся).
  `deferred probe pending: qcom-sm7150-lpass-lpi-pinctrl: Failed to get clk 'core'`
  и `snd-sm8250: MultiMedia1: error getting cpu dai name` — это не ошибки, а
  причина `-EPROBE_DEFER` (ожидание `q6afecc` / `q6asmdai`). Редкие старые
  сбои (2 из ~25 загрузок в журнале) — ADSP не опубликовал audio PD/`apr_audio_svc`
  (нет q6afe/q6asm/q6afecc), помогает перезагрузка или восстановление ADSP после
  PDM-краша (`boot -10`: в 23:49:06 PDM sensor_process упал, ADSP перезапустился,
  появились APR-сервисы).
- **aw88261**: применены остальные upstream v2 Val Packett: 3/7 log spam,
  2/7 TDM, 4/7 remove fade, 5/7 sync start. Синхронный старт на legacy q6afe
  работает: в обычном воспроизведении `start failure` нет; при стартовой
  неотмаршрутизированной попытке на загрузке остаётся одна агрегированная строка
  `start failure (-1)` на усилитель (раньше было ~200 строк `check pll lock fail`).
- **q6afe/q6v5**: убраны отладочные `printk` из `q6afe.c` (`DBG`, clk/SD-line);
  повторный `Handover signaled, but it already happened` теперь `dev_err_once`
  (surya 0116) — иначе на sm7150 прерывание handover повторяется ~4 раза/с.
- **Suspend/resume: 5/5 реальных циклов s2idle** (9–17 с; проверено по разнице
  CLOCK_BOOTTIME − CLOCK_MONOTONIC), после каждого — 4-тоновый тест проходит,
  карта на месте, крашей ADSP нет. Для этого найдены/исправлены 3 причины:
  1. `88c000.serial` (BT UART RX, irq 158) будит телефон сразу при арме wake-IRQ:
     udev-правило `/etc/udev/rules.d/91-bt-uart-no-wakeup.rules` (`power/wakeup=disabled`,
     в репозитории `suspend/91-bt-uart-no-wakeup.rules`). Bluetooth больше не
     будит из сна; входящие звонки будят через модем.
  2. `qcom_wdt`: boot-enabled watchdog (`WDOG_HW_RUNNING` без `WDOG_ACTIVE`)
     не останавливался на suspend (`qcom_wdt_suspend` проверял только
     `watchdog_active()`), его hrtimer замирал и через ~30 с `watchdog0: pretimeout
     event` → panic/ребут. Патч: останавливать/запускать при
     `watchdog_active() || watchdog_hw_running()`. Проверено: длинный сон больше не
     ребутит.
  3. `hexagonrpcd-adsp-sensorspd.service` (Conflicts=suspend.target) останавливается
     перед сном и не запускается после; хук `/usr/lib/systemd/system-sleep/50-adsp-sensorspd.sh`
     (репозиторий `suspend/50-adsp-sensorspd.sh`) через
     `systemd-run --on-active=5 --collect systemctl start ...`. Важно: systemd 261
     в этой сборке читает хуки ТОЛЬКО из `/usr/lib/systemd/system-sleep/`, файл в
     `/etc/systemd/system-sleep/` игнорируется. `--collect` и `/usr/lib/...` учтены.
- **Известный внешний дефект**: в части загрузок ADSP один раз (примерно через
  40 с после старта ADSP) падает: `PDM: service 'sensor_process' crash ... USER-PD
  DOG detects stalled initialization`. Причина — `hexagonrpcd 0.4.0` не умеет
  писать sensor registry (`/mnt/vendor/persist/sensors/registry` отсутствует/ro);
  на surya лечится патчами `packages/hexagonrpcd` (0002/0003/0005/0006 и др.) +
  монтированием vendor/persist. У нас исправлено в Фазе 3 (см. ниже:
  патченный `hexagonrpcd` + `persist` + `scripts/setup-hexagonrpcd.sh`); до фикса
  после краша ADSP восстанавливается сам (~0.2 с), но с активным WCD9375/SoundWire
  карта не пересоздаётся до ребута.
- **Тесты и сессии**: phosh может работать как greeter под `greetd` (uid 114),
  а при логине — под `user` (uid 10000). Запуск `paplay` от `user` при десктопе
  под greetd поднимает ВТОРОЙ PipeWire (`user@10000`) и конфликтует за карту
  (`Ресурс занят`, `q6asm_dai_prepare -EINVAL`). `scripts/test-four-tone.sh`
  обновлён: определяет владельца `phoc` и использует его PipeWire; ждёт
  `closed` у `/proc/asound/card0/pcm0p/sub0/status` вместо фиксированных 6 с.
- **Патчи**: в `patches/linux/` добавлены:
  0006 log spam, 0007 TDM, 0008 remove fade, 0009 sync start,
  0010 q6afe remove debug printks, 0011 handover once, 0012 qcom_wdt suspend.
  `series` обновлён. `make check-patches` теперь применяет серию последовательно
  к временному git-индексу (`GIT_INDEX_FILE`, `git read-tree HEAD`), поэтому
  работает даже на грязном локальном дереве; все 12 патчей применяются чисто и
  воспроизводят рабочее дерево. `make check-packaging` сверяет все патчи и файлы
  `suspend/`. Overlay pmaports: kernel `pkgrel=3` (все 12 патчей + 0005),
  `xiaomi-sweet-audio` `pkgrel=2` (добавлены udev-правило и sleep-hook).
- На телефоне установлены модули `snd-soc-aw88261.ko`, `q6afe.ko`,
  `qcom_q6v5.ko`, `qcom-wdt.ko` (новые/обновлённые; `q6asm`, `q6asm-dai`,
  `snd-soc-sm8250` — из Фазы 1), udev-правило и hook; бэкапы в
  `/home/user/kbackup/phase2/`. ACF-бинарь на телефоне по-прежнему генерируется
  из `firmware/acf/aw882xx_pid_2032_acf.txt` (`scripts/mk-acf.py`), сам стоковый
  блоб не используется.

## 2026-12-20: Фаза 3 начата — WCD9375/SoundWire, микрофон, стабильность ADSP

- **Микрофон работает (AMIC1/ADC1).** Добавлены патчи `0013–0018`:
  - `0013` `wcd937x` cansleep reset; `0014` pinctrl `swr_tx_data` на `gpio1`
    (встроен в ядро, поэтому пришлось собрать и установить `vmlinuz.efi`);
  - `0015` DTS `sm7150.dtsi`: `lpass_va_macro`, `lpass_tx_macro`, `lpass_rx_macro`,
    `swr1`/`swr2` (без `dcodec`, с PDC wake IRQ); `0016` reset-pinctrl WCD9375
    как gpio; `0017` L10A/L15A = 1.8 В; `0018` sweet DTS: `wcd9375`, swr codec
    slaves `swr1`/`swr2`, `MultiMedia2` + `WCD Capture` BE (`TX_CODEC_DMA_TX_3`),
    audio-routing AMIC1/2/3 + DMIC0..3, TX port mapping `<2 2 3 4>`.
  - DTS reset on sweet: `&lpass_tlmm 6` (stock LPI gpio24), active low.
- **Проверено на телефоне:** `/proc/asound/cards` → `Redmi Note 10 Pro`;
  `MultiMedia1` + `MultiMedia2 capture`; `sdw:2:0:0217:010a:00:4` (RX),
  `sdw:3:0:0217:010a:00:3` (TX); Headset Jack input. UCM `HiFi.conf`:
  добавлены `PlaybackChannels 2`, устройство `Mic` (`hw:0,1`) и cset-маршрут
  `TX DEC0 MUX=SWR_MIC`, `TX SMIC MUX0=ADC0`, `ADC1_MIXER/ADC1 Switch`,
  `TX_AIF1_CAP Mixer DEC0`, `MultiMedia2 Mixer TX_CODEC_DMA_TX_3` (в Verb и Mic).
  Loopback-тон 440 Гц через динамик → `pw-record` даёт Goertzel 440 ~230;
  `arecord -D hw:0,1` тоже работает. `scripts/test-microphone.sh` добавлен.
  DMIC0/DMIC2 и AMIC2/ADC2 (без гарнитуры) в первом тесте молчали — верхний
  микрофон/DMIC и гарнитурный mic ещё проверить.
- **Стабильность ADSP (обязательно для WCD9375/SoundWire):** без фикса ADSP
  `sensor_process` падает через ~53 с после КАЖДОЙ загрузки (read-only sensor
  registry у `hexagonrpcd 0.4.0`: `Tried to open ... for writing`; USER-PD DOG).
  С активным SoundWire после этого `IRQ sync failed to resume: -16` и
  `snd-sm8250: failed to instantiate card -16` — карта не возвращается до ребута.
  Исправлено: в `/home/user/hexagonrpc-build/...` собран патченный `hexagonrpcd`
  (commit `9f987970f9` + патчи `packaging/hexagonrpcd/0001–0006`, meson/clang,
  установлены на телефон `/usr/bin/hexagonrpcd` и `/usr/lib/libhexagonrpc.so.0.4`,
  бэкапы в `/home/user/kbackup/phase3/hexagonrpcd/`); смонтирован
  `/dev/disk/by-partlabel/persist` в `/mnt/vendor/persist`
  (`/etc/systemd/system/mnt-vendor-persist.mount`, enabled); `chmod -R a+rwX
  /mnt/vendor/persist/sensors` (нужен именно r+w, `o+w` мало — файлы были 600);
  drop-in для `hexagonrpcd-adsp-rootpd`/`-sensorspd` с
  `-R /usr/share/qcom/sm7150/Xiaomi/sweet -P /mnt/vendor/persist/sensors/registry/`
  и `RequiresMountsFor=/mnt/vendor/persist`. Сервисы `unmask`+`enable` обратно.
  В репозитории это `scripts/setup-hexagonrpcd.sh` + `packaging/hexagonrpcd/`.
  Проверено: >100 с uptime — 0 крашей ADSP, карта жива, 4-тоновый тест проходит.
  На телефоне доустановлены пакеты `meson`, `samurai`, `linux-headers`.
- **Сборка/установка ядра:** `vmlinuz.efi` собран на телефоне в
  `/home/user/kbuild` (`make LLVM=1 ARCH=arm64 -j6 vmlinuz.efi`), установлен в
  `/boot/vmlinuz` (бэкапы `/home/user/kbackup/phase3/vmlinuz.pre-phase3`,
  `sm7150-xiaomi-sweet.dtb.pre-phase3`, `snd-soc-wcd937x.ko.zst.pre-phase3`,
  `HiFi.conf.pre-phase3`). DTB пересобран с патчами 0015–0018. Первый полный
  build ядра на телефоне занял ~1 ч (LTO thin); модули/DTB быстрые.
  `scripts/build-modules.sh`/`install-modules.sh` теперь включают все
  WCD9375/SoundWire/LPASS-модули плюс `vmlinuz.efi` (`BUILD_KERNEL=0`/`INSTALL_KERNEL=0`
  для итераций).
- **Тесты после изменений:** `scripts/test-four-tone.sh` проходит (ALSA 440/880 →
  PW 880/440); `scripts/test-microphone.sh` — loopback 440 OK; `make check-patches`
  (18 патчей), `make check-acf`, `make check-packaging` проходят.
  UCM установлен на телефон и синхронизирован в packaging.
- **Следующее (Фаза 3):** наушники (RX playback BE `RX_CODEC_DMA_RX_0` +
  `RX_CODEC_DMA_RX_0`/`HPHL_OUT`/`HPHR_OUT` + UCM Headphones + MBHC jack),
  проверить верхний/DMIC микрофон, гарнитурный mic (AMIC2 с гарнитурой), earpiece,
  затем q6voice.
