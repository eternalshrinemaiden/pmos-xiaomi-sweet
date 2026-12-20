# AW88263S ACF configuration (open register table + generated binary)

English | [Русский](README.ru.md)

The AW88263S ACF profile used by the sweet speaker path is now shipped as a
readable register table instead of an opaque blob:

- `acf/aw882xx_pid_2032_acf.txt` — decoded ACF container: file metadata plus
  four register tables (profile 0 = Music and profile 10 = Receiver for
  channel 0 = top speaker `0x34` and channel 1 = bottom speaker `0x35`, 45 and
  44 `u16` register/value pairs respectively).
- `../scripts/mk-acf.py` — standard-library Python generator that rebuilds the
  1304-byte `aw882xx_pid_2032_acf.bin` (outer header, DDE table, inner register
  bins, check sums and CRC8) expected by the `aw88261`/`aw88395` driver.
- `../scripts/install-configs.sh` and the `xiaomi-sweet-audio` pmaports package
  generate the binary automatically and install it as
  `/usr/lib/firmware/qcom/sm7150/xiaomi/sweet/aw882xx_pid_2032_acf.bin` and
  `/usr/lib/firmware/aw88261_acf.bin`.

## What the ACF contains

The ACF ("Awinic Configuration File") is a **configuration-data container**,
not an executable firmware image for the AW88263S (the chip has no programmable
DSP). It contains:

- outer header (`id = 0x0a15f908`, project `A2032`, custom `XiaoMiKliu`,
  4 DDE entries of 64 bytes each);
- one inner "register bin" section per channel/profile (60-byte header +
  register count + `u16` index / `u16` value pairs);
- data CRC8 (polynomial `0x8c`, LSB-first) per section and a 32-bit check sum
  in each section header.

The Linux driver `sound/soc/codecs/aw88261.c` parses this format through
`aw88395_lib.c` and writes the register pairs to the amplifier during firmware
download. `scripts/mk-acf.py` is an independent standard-library implementation
written from that public GPL-2.0 kernel driver layout; it contains no vendor
source code.

## Generation and verification

```sh
# build the binary (also available as "make acf", which writes it to artifacts/firmware/)
python3 scripts/mk-acf.py firmware/acf/aw882xx_pid_2032_acf.txt \
    -o aw882xx_pid_2032_acf.bin

# optional: compare against a stock blob extracted from your own MIUI ROM
./scripts/extract-stock-audio.sh \
    /path/to/sweet_global_images_V14.0.8.0.TKFMIXM_*.tgz artifacts/stock-extract
python3 scripts/mk-acf.py firmware/acf/aw882xx_pid_2032_acf.txt \
    --verify artifacts/stock-extract/vendor-audio/firmware/awinic/aw882xx_pid_2032_acf.bin

# install UCM configs and the generated firmware on the phone
sudo ./scripts/install-configs.sh
```

Expected binary characteristics: **1304 bytes**, SHA-512
`8d18fbc6a6378b5e98bb4538d791cc9d19e00ef6acf1a7361f0331664e2850cbd3056fa8447ad8d300b8f540fac2c46588cdb7bfbe14e30dbc670fc603bb299e`.
`make check-acf` builds the binary, checks it against this SHA-512, and also
compares it byte-for-byte with a local stock blob if one is present (the stock
blob has the same size and SHA-512).

## Provenance and legal note

The register values in `acf/aw882xx_pid_2032_acf.txt` were extracted from the
stock MIUI 14 `V14.0.8.0.TKFMIXM` vendor image
(`vendor/firmware/awinic/aw882xx_pid_2032_acf.bin`, 1304 bytes). This is a
direct transcription of functional hardware configuration data, **not** a
clean-room reimplementation of vendor code; there is no vendor driver source
or executable firmware in the file. This project is an independent technical
documentation and compatibility effort, not an official Xiaomi or Awinic
project, and it does not claim any permission or endorsement from the vendors.

The original vendor binary remains a proprietary Awinic / Xiaomi file. It is
not stored in git and is not redistributed by this repository (the generated
binary is byte-identical to the stock blob and is produced locally from the
text table). Redistribution of the vendor binary itself may be restricted by
the vendor's terms and copyright law; rules vary by jurisdiction. If you
redistribute the project, keep the provenance above accurate and do not claim
a clean-room origin.
