# Upstream firmware notes (`firmware-xiaomi-sweet`)

English | [Русский](README.ru.md)

The AW88263S ACF configuration for sweet is no longer distributed as an opaque
vendor blob: this repository tracks the decoded register table
(`firmware/acf/aw882xx_pid_2032_acf.txt`) and a generator
(`scripts/mk-acf.py`) that rebuilds `aw882xx_pid_2032_acf.bin` byte-for-byte.

The `xiaomi-sweet-audio` package builds the binary from that table at package
build time and installs it to:

- `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin`
- `/usr/lib/firmware/aw88261_acf.bin` (fallback filename)

A separate `firmware-xiaomi-sweet` repository is therefore not required for
this audio setup. If its maintainers prefer to ship the vendor's original
binary under the same terms as the other proprietary firmware files there
(`https://github.com/sm7150-mainline/firmware-xiaomi-sweet`), the file path
would be:

```
usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin
```

Do not add the stock vendor blob to this audio repository; the decoded register
table is a transcription of functional hardware configuration data, not a
clean-room reimplementation. See `firmware/README.md` for provenance and legal
notes.
