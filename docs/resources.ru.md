# Ресурсы и ссылки

[English](resources.md) | Русский

Большие файлы и распакованные рабочие копии лежат в `artifacts/` (gitignored); здесь
указано, откуда они взяты.

## Стоковый fastboot ROM Xiaomi MIUI (sweet)

- Файл: `sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz`
- Размер: 7 075 378 480 байт (~6,6 ГиБ), MD5 `86d031c6926ef5ae5296ef2e412c0156`
- Основной CDN: `https://cdnorg.d.miui.com/V14.0.8.0.TKFMIXM/sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz`
- Зеркало: `https://bn.d.miui.com/V14.0.8.0.TKFMIXM/sweet_global_images_V14.0.8.0.TKFMIXM_20231016.0000.00_13.0_global_86d031c692.tgz`
- Альтернативный Recovery ROM (4,1 ГБ): `https://cdnorg.d.miui.com/V14.0.8.0.TKFMIXM/miui_SWEETGlobal_V14.0.8.0.TKFMIXM_3e19ed98ed_13.0.zip`
  (MD5 `3e19ed98edfbc83244098ace50e3255a`)

## Исходники / прошивки

- Ядро: `https://github.com/sm7150-mainline/linux` (здесь используется тег `v7.1_rc3`;
  архив `https://github.com/sm7150-mainline/linux/archive/refs/tags/v7.1_rc3.tar.gz`)
- ALSA UCM: `https://github.com/sm7150-mainline/alsa-ucm-conf`
  (ветки `master` и `wcd`)
- Прошивка sweet: `https://github.com/sm7150-mainline/firmware-xiaomi-sweet`
- Исходники стокового ядра: `https://github.com/MiCode/Xiaomi_Kernel_OpenSource`
  (ветка `sweet-r-oss`)
- Референс bring-up звука SM7150: `https://github.com/woodyst/surya-pmos`
  - патч `0005`: `sm8250: call set_fmt() on every codec DAI in a BE link`
- Референс патчей сброса/wrap Q6ASM: `https://github.com/m0s4ik/thinksmart-view-debian`
  (`driver/q6asm/README.md`)

## Обсуждения в upstream

- Серия исправлений/чистки Awinic AW88261 (Val Packett, v2):
  - `https://lkml.iu.edu/2605.2/04161.html` — 1/7 поддержка смены частоты и разрядности
  - `https://lkml.iu.edu/2605.2/04162.html` — 2/7 поддержка TDM
  - `https://lkml.iu.edu/2605.2/04165.html` — 3/7 уменьшение спама в логах
  - `https://lkml.iu.edu/2605.2/04163.html` — 4/7 убрать fade in/out при старте/остановке
  - `https://lkml.iu.edu/2605.2/04166.html` — 5/7 убрать асинхронный старт
  - `https://lkml.iu.edu/2605.2/04167.html` — 6/7 исправить неверные маски boost-регистров
  - `https://lkml.iu.edu/2605.2/04168.html` — 7/7 сделать управление громкостью рабочим
- Исправления Q6ASM в upstream:
  - `54e89fab723d` — сброс позиций PCM при подготовке потока
  - `222d04cf55bc` — wrap позиции полного кольца в 0
  - `https://github.com/m0s4ik/thinksmart-view-debian/blob/main/driver/q6asm/README.md`
- Страница продукта Awinic (datasheet/драйвер): `https://www.awinic.com/en/productDetail/AW88263SCSR`

## Использованные инструменты

- `pmbootstrap` 3.13.0
- Alpine `clang` 22.1.3 / `lld` / `llvm`, `make`, `bison`, `flex`, `bc`, `perl`,
  `openssl-dev`, `elfutils-dev`, `zstd`, `kmod`, `pahole`, `xz`, `cpio`, `dtc`
- `alsa-utils`, `pipewire`, `pipewire-pulse`, `wireplumber`
- `simg2img`, `lpunpack`, `7z`, `dtc` на хосте для распаковки стокового ROM
