# Прошивка AW88263S ACF (проприетарный бинарь вендора)

[English](README.md) | Русский

Профиль AW88263S ACF (`aw882xx_pid_2032_acf.bin`, chip ID `0x2032`, 1304 байта)
является проприетарной прошивкой вендора Awinic / Xiaomi. Она **не**
распространяется в этом репозитории и **не покрывается** open-source
лицензиями проекта.

## Правовая заметка

Файл можно извлечь из стокового ROM Xiaomi Redmi Note 10 Pro (sweet), который
вы легально имеете / вправе использовать, для совместимости со своим устройством.
Распространение или публичный хостинг бинаря может быть ограничен условиями
вендора и авторским правом; поэтому репозиторий его не включает. Правила зависят
от юрисдикции; если сомневаетесь — не распространяйте бинарь и храните его только
на своём устройстве/в личном бэкапе.

## Как легально извлечь из собственного стокового ROM

1. Скачайте стоковый fastboot ROM MIUI для `sweet` (например, Global
   `V14.0.8.0.TKFMIXM`; ссылки и контрольные суммы — в `docs/resources.ru.md`).
2. Запустите скрипт извлечения из репозитория:

   ```sh
   ./scripts/extract-stock-audio.sh \
       /path/to/sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz \
       artifacts/stock-extract
   ```

   Скрипт извлекает `vendor-audio/firmware/awinic/aw882xx_pid_2032_acf.bin`
   (среди прочих файлов аудио вендора).
3. Положите ACF-бинарь в локальный игнорируемый каталог, который использует
   установщик:

   ```sh
   mkdir -p artifacts/firmware
   cp artifacts/stock-extract/vendor-audio/firmware/awinic/aw882xx_pid_2032_acf.bin \
      artifacts/firmware/aw882xx_pid_2032_acf.bin
   ```

   Либо передайте путь явно при установке:
   `ARTIFACTS_FW=/path/to/aw882xx_pid_2032_acf.bin sudo ./scripts/install-configs.sh`

   Если установлен пакет `xiaomi-sweet-audio` из `packaging/pmaports/`, можно
   поставить извлечённый бинарь через его помощник:

   ```sh
   sudo xiaomi-sweet-install-acf /path/to/aw882xx_pid_2032_acf.bin
   ```

4. Установите UCM-конфиги и прошивку:

   ```sh
   sudo ./scripts/install-configs.sh
   ```

Установщик копирует бинарь в:

- `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
- `/usr/lib/firmware/aw88261_acf.bin` (запасное имя)

и выставляет права `0644`.
