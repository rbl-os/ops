#!/usr/bin/env python3
"""Create a minimal El Torito ISO9660 image from a GRUB standalone boot image.

This is a self-contained fallback used when xorriso/grub-mkrescue is not
available. GRUB carries the kernel and grub.cfg inside its embedded memdisk, so
the ISO only needs a valid volume descriptor set, boot catalog, and the boot
image itself.
"""

import struct
import sys

SECTOR = 2048


def le16(value):
    return struct.pack("<H", value)


def be16(value):
    return struct.pack(">H", value)


def both16(value):
    return le16(value) + be16(value)


def le32(value):
    return struct.pack("<I", value)


def be32(value):
    return struct.pack(">I", value)


def both32(value):
    return le32(value) + be32(value)


def date7():
    return bytes([126, 1, 1, 0, 0, 0, 0])


def date17():
    return b"2026010100000000\x00"


def dir_record(identifier, extent, size, flags):
    id_len = len(identifier)
    record_len = 33 + id_len
    pad = 1 if record_len % 2 else 0
    record_len += pad

    record = bytearray()
    record.append(record_len)
    record.append(0)
    record += both32(extent)
    record += both32(size)
    record += date7()
    record.append(flags)
    record.append(0)
    record.append(0)
    record += both16(1)
    record.append(id_len)
    record += identifier
    record += b"\x00" * pad
    return bytes(record)


def primary_volume_descriptor(total_sectors, path_table_size, path_lba, root_lba):
    pvd = bytearray(SECTOR)
    pvd[0] = 1
    pvd[1:6] = b"CD001"
    pvd[6] = 1
    pvd[8:40] = b" " * 32
    pvd[40:72] = b"RBOS".ljust(32)
    pvd[80:88] = both32(total_sectors)
    pvd[120:124] = both16(1)
    pvd[124:128] = both16(1)
    pvd[128:132] = both16(SECTOR)
    pvd[132:140] = both32(path_table_size)
    pvd[140:144] = le32(path_lba)
    pvd[144:148] = le32(0)
    pvd[148:152] = be32(path_lba)
    pvd[152:156] = be32(0)

    root_record = dir_record(b"\x00", root_lba, SECTOR, 0x02)
    pvd[156:156 + len(root_record)] = root_record

    pvd[190:318] = b" " * 128
    pvd[318:446] = b" " * 128
    pvd[446:574] = b" " * 128
    pvd[574:702] = b"RBOS".ljust(128)
    pvd[702:739] = b" " * 37
    pvd[739:776] = b" " * 37
    pvd[776:813] = b" " * 37
    pvd[813:830] = date17()
    pvd[830:847] = date17()
    pvd[847:864] = date17()
    pvd[864:881] = date17()
    pvd[881] = 1
    return bytes(pvd)


def boot_record_volume_descriptor(catalog_lba):
    descriptor = bytearray(SECTOR)
    descriptor[0] = 0
    descriptor[1:6] = b"CD001"
    descriptor[6] = 1
    descriptor[7:39] = b"EL TORITO SPECIFICATION".ljust(32, b"\x00")
    descriptor[39:71] = b"\x00" * 32
    descriptor[71:75] = le32(catalog_lba)
    return bytes(descriptor)


def volume_descriptor_terminator():
    descriptor = bytearray(SECTOR)
    descriptor[0] = 255
    descriptor[1:6] = b"CD001"
    descriptor[6] = 1
    return bytes(descriptor)


def path_table(root_lba, big_endian):
    entry = bytearray()
    entry.append(1)
    entry.append(0)
    entry += be32(root_lba) if big_endian else le32(root_lba)
    entry += be16(1) if big_endian else le16(1)
    entry.append(0)
    if len(entry) % 2:
        entry.append(0)
    return bytes(entry)


def boot_catalog(image_lba, image_size):
    sector_count = (image_size + 511) // 512
    if sector_count > 0xFFFF:
        raise ValueError("boot image exceeds El Torito sector-count limit")

    catalog = bytearray(SECTOR)
    catalog[0] = 1
    catalog[1] = 0
    catalog[2:4] = b"\x00\x00"
    catalog[4:28] = b"RBOS BOOT".ljust(24, b"\x00")
    catalog[30:32] = b"\x55\xAA"

    words = struct.unpack("<16H", bytes(catalog[0:32]))
    catalog[28:30] = le16((-sum(words)) & 0xFFFF)

    catalog[32] = 0x88
    catalog[33] = 0
    catalog[34:36] = le16(0)
    catalog[36] = 0
    catalog[37] = 0
    catalog[38:40] = le16(sector_count)
    catalog[40:44] = le32(image_lba)
    return bytes(catalog)


def build(standalone_path, output_path):
    with open(standalone_path, "rb") as handle:
        standalone = handle.read()

    if len(standalone) <= SECTOR:
        raise ValueError("standalone GRUB image is missing its core payload")

    cdboot = bytearray(standalone[:SECTOR])
    core = standalone[SECTOR:]

    pvd_lba = 16
    boot_record_lba = 17
    terminator_lba = 18
    catalog_lba = 19
    path_l_lba = 20
    path_m_lba = 21
    root_lba = 22
    boot_lba = 23
    core_lba = 24

    cdboot[8:12] = le32(pvd_lba)
    cdboot[12:16] = le32(boot_lba)
    cdboot[16:20] = le32(len(core))
    cdboot[20:24] = le32(0)

    path_size = len(path_table(root_lba, False))
    core_sectors = (len(core) + SECTOR - 1) // SECTOR
    total_sectors = core_lba + core_sectors

    data = bytearray(total_sectors * SECTOR)

    def put(lba, payload):
        start = lba * SECTOR
        data[start:start + len(payload)] = payload

    put(pvd_lba, primary_volume_descriptor(total_sectors, path_size,
                                           path_l_lba, root_lba))
    put(boot_record_lba, boot_record_volume_descriptor(catalog_lba))
    put(terminator_lba, volume_descriptor_terminator())
    put(catalog_lba, boot_catalog(boot_lba, SECTOR))
    put(path_l_lba, path_table(root_lba, False))
    put(path_m_lba, path_table(root_lba, True))

    root = bytearray(SECTOR)
    dot = dir_record(b"\x00", root_lba, SECTOR, 0x02)
    dotdot = dir_record(b"\x01", root_lba, SECTOR, 0x02)
    root[0:len(dot)] = dot
    root[len(dot):len(dot) + len(dotdot)] = dotdot
    put(root_lba, bytes(root))

    put(boot_lba, bytes(cdboot))
    put(core_lba, core)

    with open(output_path, "wb") as handle:
        handle.write(data)


def main(argv):
    if len(argv) != 3:
        print("usage: mkiso.py <boot-image> <output.iso>", file=sys.stderr)
        return 2
    build(argv[1], argv[2])
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
