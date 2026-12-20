# Заметки по прошивке для upstream (`firmware-xiaomi-sweet`)

[English](README.md) | Русский

Профиль AW88263S ACF `aw882xx_pid_2032_acf.bin` — проприетарный бинарь
Awinic/Xiaomi и **не входит** в этот репозиторий. Есть два легальных пути
распространения:

1. **Пользователь устанавливает его локально** (рекомендуемый вариант по
   умолчанию, именно на него рассчитан пакет `xiaomi-sweet-audio`). Пакет
   устанавливает `xiaomi-sweet-install-acf`; после извлечения бинаря из
   стокового ROM MIUI для sweet пользователь выполняет:

   ```sh
   sudo xiaomi-sweet-install-acf /path/to/aw882xx_pid_2032_acf.bin
   ```

   Помощник записывает его в:
   - `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
   - `/usr/lib/firmware/aw88261_acf.bin` (запасное имя)

2. **Добавить его в отдельный репозиторий `firmware-xiaomi-sweet`** (только
   если его мейнтейнеры примут вендорский бинарь на тех же условиях, что и
   остальные проприетарные файлы, уже поставляемые там,
   `https://github.com/sm7150-mainline/firmware-xiaomi-sweet`). Пакет ставит
   дерево репозитория относительно `/`, поэтому файл нужно положить в:

   ```
   usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin
   ```

   После этого поднимите `pkgver` `firmware-xiaomi-sweet` в pmaports и ставьте
   бинарь на телефон. Запасная копия `/usr/lib/firmware/aw88261_acf.bin` не
   обязательна, если в DTS используется `firmware-name` выше.

Не добавляйте бинарь в этот аудио-репозиторий и не публикуйте его из пакета без
проверки лицензии вендора и местного законодательства. Инструкция по извлечению
из стокового ROM — в `firmware/README.md`.
