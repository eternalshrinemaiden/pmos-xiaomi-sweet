# Распространение и упаковка

[English](README.md) | Русский

В этом каталоге лежат материалы для распространения поддержки звука xiaomi-sweet
другим пользователям postmarketOS без ручного патчирования ядра.

Есть пять слоёв:

1. **Ядро** — `patches/linux/0001..0022` добавляют поддержку AW88263S в `aw88261`
   (включая оставшиеся upstream-патчи v2: TDM, лог-спам, удаление fade, синхронный
   старт), исправления сброса/wrap Q6ASM и отладочных printk Q6AFE, `set_fmt()`
   для всех codec DAI в BE-линке, аудио-узлы DTS sweet, дедупликацию лога handover,
   фикс suspend для boot-enabled watchdog в `qcom_wdt`, bring-up WCD9375/SoundWire
   для микрофона (LPASS-макросы, SWR-контроллеры, reset pinctrl, питания 1.8 В,
   capture DAI-link), playback в наушники WCD9375 (`WCD Playback` + HP routing),
   pinctrl-фикс RX SWR `gpio5`, защиту `q6dsp-lpass-clocks` от NULL drvdata и
   маршрут ADC2/гарнитурного микрофона на `TX SWR_ADC0`. Pinctrl-фиксы LPASS
   (`0014`/`0020`) встроены в ядро.
2. **Userspace UCM** — `ucm/` содержит конфигурацию ALSA UCM2 для звуковой карты
   `Redmi Note 10 Pro` (стерео-динамики, левый канал → верхний динамик, правый →
   нижний, WCD9375 `Headphones` с jack detection/auto-switch и устройства
   WCD9375 `Mic`/`Headset Mic` на `MultiMedia3`).
3. **Конфигурация ACF** — проприетарный бинарь `aw882xx_pid_2032_acf.bin` заменён
   декодированной таблицей регистров в `firmware/acf/` и генератором
   (`scripts/mk-acf.py`), который собирает бинарь байт-в-байт. Пакет собирает и
   устанавливает его автоматически; стоковый бинарь не нужен.
4. **Исправления suspend/PM** — `suspend/` содержит udev-правила, отключающие
   пробуждение по UART Bluetooth и выводящие контроллеры SoundWire из runtime
   autosuspend, и system-sleep hook, перезапускающий
   `hexagonrpcd-adsp-sensorspd` после сна.
5. **Стабильный ADSP с SoundWire** — `packaging/hexagonrpcd/` +
   `scripts/setup-hexagonrpcd.sh` собирают патченный `hexagonrpcd` с записываемым
   sensor registry, монтируют `persist` в `/mnt/vendor/persist` и ставят drop-in
   для rootpd/sensorspd. Drop-in sensorspd также ждёт rootpd (`wait-rootpd.conf`:
   `After=` + `ExecStartPre=/bin/sleep 1`) против гонки FastRPC attach, из-за
   которой `sensor_process` зависал примерно в половине загрузок. Без патченного
   демона краш ADSP `sensor_process` через ~53 с оставляет карту
   WCD9375/SoundWire неспособной пересоздаться до перезагрузки.

## Overlay для pmaports

`packaging/pmaports/` — самодостаточный overlay для дерева pmaports
(postmarketOS или форк Nura, проверено на pmaports `main` по состоянию на
2026-12-20):

- `device/community/linux-postmarketos-qcom-sm7150/` — APKBUILD ядерного пакета со
  всеми двадцатью двумя патчами в `source`/`sha512sums`, сами патчи и
  `config-postmarketos-qcom-sm7150.aarch64`. `pkgrel` поднят до `8`;
  `xiaomi-sweet-audio` — до `pkgrel=8` (UCM Earpiece/Top Mic и udev-правило
  SoundWire PM).
- `device/community/xiaomi-sweet-audio/` — дополнительный пакет
  `xiaomi-sweet-audio`, который устанавливает:
  - `/usr/share/alsa/ucm2/Xiaomi/sweet/HiFi.conf`
  - `/usr/share/alsa/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`
  - `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin` и
    `/usr/lib/firmware/aw88261_acf.bin` — прошивку AW88263S ACF, собираемую во
    время сборки пакета из `aw882xx_pid_2032_acf.txt` (`makedepends="python3"`);
  - `/etc/udev/rules.d/91-bt-uart-no-wakeup.rules` — отключает wake-линию
    `88c000.serial`, которая абортит suspend;
  - `/usr/lib/systemd/system-sleep/50-adsp-sensorspd.sh` — перезапускает
    `hexagonrpcd-adsp-sensorspd` после сна.

Применение к checkout pmaports:

```sh
# при необходимости сначала склонируйте pmaports, затем:
packaging/pmaports/apply-to-pmaports.sh /path/to/pmaports
```

Скрипт сохраняет существующий `APKBUILD` ядра в
`APKBUILD.pre-xiaomi-sweet.bak` перед заменой. Overlay основан на состоянии
pmaports от 2026-12-20; если upstream pmaports сильно ушёл вперёд, лучше
перенести список патчей в актуальный `APKBUILD`, а не перезаписывать его.

Сборка пакетов через pmbootstrap (`deviceinfo_codename` — `qcom-sm7150`):

```sh
pmbootstrap build linux-postmarketos-qcom-sm7150
pmbootstrap build xiaomi-sweet-audio
```

Затем разверните их обычным способом через pmbootstrap (`pmbootstrap install`
или APK-репозиторий) и перезагрузите телефон. Прошивку ACF ставит пакет
`xiaomi-sweet-audio`; извлекать стоковый бинарь пользователю не нужно.

Для публичного репозитория пакеты нужно собрать и опубликовать (например,
`pmbootstrap` + подписанный индекс APK) либо отправить в pmaports как merge
request. Не добавляйте стоковый бинарь вендора в этот репозиторий: его заменяют
открытая таблица регистров и генератор.

## Отправка в upstream

Готовые к копированию файлы и заметки для upstream-репозиториев находятся в
`packaging/upstream/`:

- `upstream/linux/` — соответствие патчей ядра upstream-сериям/коммитам и что
  отправлять в `sm7150-mainline/linux` / mainline.
- `upstream/alsa-ucm-conf/` — два UCM-файла в структуре дерева
  `sm7150-mainline/alsa-ucm-conf` (или upstream `alsa-ucm-conf`).
- `upstream/firmware-xiaomi-sweet/` — заметки о возможном добавлении ACF в
  отдельный репозиторий `firmware-xiaomi-sweet`, если его мейнтейнеры это
  примут.

## Проверки

`make check-packaging` проверяет, что файлы в `packaging/` совпадают с
каноническими `patches/linux/`, `ucm/`, `suspend/`, `firmware/acf/` и
`scripts/mk-acf.py`.
Запускайте его после изменения этих файлов и при необходимости обновляйте
`sha512sums` в APKBUILD доп. пакета. `make check-acf` пересобирает бинарь ACF из
текстовой таблицы и сверяет его с локальным стоковым бинарём, если он есть.
