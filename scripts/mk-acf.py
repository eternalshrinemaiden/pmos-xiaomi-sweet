#!/usr/bin/env python3
"""Build an AW88263S ACF binary from a readable register-profile table.

This is an independent implementation written from the public ACF container
layout in the Linux kernel driver (sound/soc/codecs/aw88395/aw88395_lib.c,
aw88395_lib.h and aw88395_data_type.h, GPL-2.0-only); it contains no vendor
source code.  The input format
is described at the top of firmware/acf/aw882xx_pid_2032_acf.txt.  The output
is the ACF container that sound/soc/codecs/aw88261.c loads via
request_firmware() and parses with aw88395_lib.c (outer header, DDE table,
inner "register bin" sections with CRC8/check-sum validation).

Only the Python standard library is used.
"""

import argparse
import struct
import sys

ACF_FILE_ID = 0x0A15F908
PROJECT_NAME_MAX = 24
CUSTOMER_NAME_MAX = 16
CFG_VERSION_MAX = 4
DEV_NAME_MAX = 16
PROFILE_STR_MAX = 32

OUTER_HDR_SIZE = 80
DDE_SIZE = 64
SEC_HDR_SIZE = 60
REG_SIZE = 4
CRC8_POLYNOMIAL = 0x8C

DDE_TYPE_DEFAULT = 2
DDE_DATA_TYPE_HDR_REG = 4
SEC_HEADER_VERSION = 0x01000000
SEC_DATA_TYPE_REGISTER = 0
SEC_DATA_VERSION = 1
REG_BYTE_LEN = 2
DATA_BYTE_LEN = 2


class ParseError(Exception):
    pass


def parse_int(text, what):
    try:
        return int(text, 0)
    except ValueError:
        raise ParseError("invalid %s: %r" % (what, text))


def parse_text(text):
    meta = {}
    sections = []
    cur = None
    seen_sections = set()

    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        if line.startswith("[") and line.endswith("]"):
            name = line[1:-1].strip()
            if name == "file":
                cur = meta
            elif name == "section":
                cur = {"regs": []}
                sections.append(cur)
            else:
                raise ParseError("line %d: unknown block [%s]" % (lineno, name))
            continue
        if cur is None:
            raise ParseError("line %d: data before [file]/[section]" % lineno)

        parts = line.split()
        if parts[0] == "reg":
            if len(parts) != 3:
                raise ParseError("line %d: expected 'reg <addr> <value>'" % lineno)
            if "regs" not in cur:
                raise ParseError("line %d: reg outside [section]" % lineno)
            addr = parse_int(parts[1], "register address")
            value = parse_int(parts[2], "register value")
            if not 0 <= addr <= 0xFFFF or not 0 <= value <= 0xFFFF:
                raise ParseError("line %d: register address/value must be 16-bit" % lineno)
            cur["regs"].append((addr, value))
            continue

        if "=" not in line:
            raise ParseError("line %d: expected 'key = value' or 'reg ...'" % lineno)
        key, value = (x.strip() for x in line.split("=", 1))
        if key in cur:
            raise ParseError("line %d: duplicate key %r" % (lineno, key))
        cur[key] = value

    if not meta:
        raise ParseError("missing [file] block")
    if not sections:
        raise ParseError("missing [section] blocks")
    for sec in sections:
        if "regs" not in sec or not sec["regs"]:
            raise ParseError("[section] without any reg lines")
        if "channel" not in sec or "profile" not in sec:
            raise ParseError("[section] requires channel and profile")
        ident = (parse_int(sec["channel"], "channel"),
                 parse_int(sec["profile"], "profile"))
        if ident in seen_sections:
            raise ParseError("duplicate channel/profile pair %r" % (ident,))
        seen_sections.add(ident)
    return meta, sections


def pad_ascii(value, size, what):
    raw = value.encode("ascii")
    if len(raw) > size:
        raise ParseError("%s is longer than %d bytes: %r" % (what, size, value))
    return raw.ljust(size, b"\0")


def parse_version(value):
    try:
        raw = bytes.fromhex(value.replace(" ", ""))
    except ValueError:
        raise ParseError("version must be 4 hex bytes, got %r" % value)
    if len(raw) != CFG_VERSION_MAX:
        raise ParseError("version must be exactly 4 bytes, got %r" % value)
    return raw


def build_crc8_table():
    table = []
    for i in range(256):
        crc = i
        for _ in range(8):
            if crc & 1:
                crc = (crc >> 1) ^ CRC8_POLYNOMIAL
            else:
                crc >>= 1
        table.append(crc)
    return table


CRC8_TABLE = build_crc8_table()


def crc8(data):
    crc = 0
    for byte in data:
        crc = CRC8_TABLE[crc ^ byte]
    return crc


def build_section(sec):
    regs = sec["regs"]
    reg_num = len(regs)
    bin_data_len = 4 + reg_num * REG_SIZE
    chip = pad_ascii(sec.get("chip", "AW88263S"), 8, "chip")
    ui_ver = parse_int(sec["ui_ver"], "ui_ver")
    if not 0 <= ui_ver <= 0xFFFFFFFF:
        raise ParseError("ui_ver out of range: %r" % sec["ui_ver"])

    out = bytearray()
    out += struct.pack("<I", 0)                # check_sum placeholder
    out += struct.pack("<I", SEC_HEADER_VERSION)
    out += struct.pack("<I", SEC_DATA_TYPE_REGISTER)
    out += struct.pack("<I", SEC_DATA_VERSION)
    out += struct.pack("<I", bin_data_len)
    out += struct.pack("<I", ui_ver)
    out += chip
    out += struct.pack("<I", REG_BYTE_LEN)
    out += struct.pack("<I", DATA_BYTE_LEN)
    out += struct.pack("<I", 0)                # device_addr
    out += b"\0" * 16                          # reserved header area
    out += struct.pack("<I", reg_num)
    for addr, value in regs:
        out += struct.pack("<HH", addr, value)

    if len(out) != SEC_HDR_SIZE + REG_SIZE + reg_num * REG_SIZE:
        raise ParseError("internal section size mismatch")

    checksum = sum(out[4:]) & 0xFFFFFFFF
    out[0:4] = struct.pack("<I", checksum)
    return bytes(out)


def build_binary(meta, sections):
    if "id" not in meta:
        raise ParseError("[file] requires id")
    if "project" not in meta or "custom" not in meta or "version" not in meta:
        raise ParseError("[file] requires project, custom and version")
    if "hdr_version" not in meta:
        raise ParseError("[file] requires hdr_version")

    file_id = parse_int(meta["id"], "id")
    author_id = parse_int(meta.get("author_id", "0"), "author_id")
    hdr_version = parse_int(meta["hdr_version"], "hdr_version")
    version = parse_version(meta["version"])
    project = pad_ascii(meta["project"], PROJECT_NAME_MAX, "project")
    custom = pad_ascii(meta["custom"], CUSTOMER_NAME_MAX, "custom")

    ddt_num = len(sections)
    ddt_size = ddt_num * DDE_SIZE
    hdr_offset = OUTER_HDR_SIZE
    data_offset = OUTER_HDR_SIZE + ddt_size

    ddes = bytearray()
    payload = bytearray()
    for sec in sections:
        channel = parse_int(sec["channel"], "channel")
        profile = parse_int(sec["profile"], "profile")
        if not 0 <= channel <= 0xFFFF or not 0 <= profile <= 0xFFFF:
            raise ParseError("channel/profile out of range")
        sec_bytes = build_section(sec)
        crc = crc8(sec_bytes)
        dde = struct.pack(
            "<I16sHHHHIIII20s",
            DDE_TYPE_DEFAULT,
            pad_ascii("aw882xx", DEV_NAME_MAX, "dev_name"),
            channel,
            0xFFFF,
            0xFFFF,
            profile,
            DDE_DATA_TYPE_HDR_REG,
            len(sec_bytes),
            data_offset,
            crc,
            b"\0" * 20,
        )
        if len(dde) != DDE_SIZE:
            raise ParseError("internal DDE size mismatch")
        ddes += dde
        payload += sec_bytes
        data_offset += len(sec_bytes)

    header = struct.pack(
        "<I24s16s4sIIIIIIII",
        file_id,
        project,
        custom,
        version,
        author_id,
        ddt_size,
        ddt_num,
        hdr_offset,
        hdr_version,
        0,
        0,
        0,
    )
    if len(header) != OUTER_HDR_SIZE:
        raise ParseError("internal header size mismatch")
    return header + ddes + payload


def main():
    parser = argparse.ArgumentParser(
        description="Build an AW88263S ACF binary from a text register table."
    )
    parser.add_argument("source", help="ACF text source (aw882xx_pid_2032_acf.txt)")
    parser.add_argument("-o", "--output", help="output binary (default: stdout)")
    parser.add_argument(
        "--verify",
        metavar="BLOB",
        help="compare the generated bytes with an existing binary (e.g. stock blob)",
    )
    args = parser.parse_args()

    try:
        with open(args.source, "r", encoding="utf-8") as f:
            meta, sections = parse_text(f.read())
        image = build_binary(meta, sections)
    except (OSError, ParseError) as err:
        print("mk-acf: %s" % err, file=sys.stderr)
        return 2

    if args.verify:
        try:
            with open(args.verify, "rb") as f:
                ref = f.read()
        except OSError as err:
            print("mk-acf: %s" % err, file=sys.stderr)
            return 2
        if image != ref:
            diff = next(
                (i for i, (a, b) in enumerate(zip(image, ref)) if a != b),
                min(len(image), len(ref)),
            )
            print(
                "mk-acf: mismatch with %s (generated %d bytes, reference %d bytes, "
                "first difference at offset 0x%x)"
                % (args.verify, len(image), len(ref), diff),
                file=sys.stderr,
            )
            return 1
        print(
            "mk-acf: %d bytes match %s" % (len(image), args.verify),
            file=sys.stderr,
        )

    if args.output:
        try:
            with open(args.output, "wb") as f:
                f.write(image)
        except OSError as err:
            print("mk-acf: %s" % err, file=sys.stderr)
            return 2
    elif not args.verify:
        sys.stdout.buffer.write(image)
    return 0


if __name__ == "__main__":
    sys.exit(main())
