# Give every allocated section its own file address before gdb reads the .ko.
#
# gdb applies a DW_OP_addr as "section address + offset", then finds the
# allocated section whose range contains that result. In this .ko every
# section starts at 0 and .text is first, so a .bss offset such as 0x20 is
# treated as code. The kernel still loads the original file. gdb reads the
# copy, and -s supplies the real runtime base.

import os
import struct


def prepare(module_file, bases):
    """Return (path, note). path is a rewritten copy, or module_file."""
    if not bases:
        return module_file, None
    try:
        blob = bytearray(open(module_file, "rb").read())
    except OSError:
        return module_file, None
    if len(blob) < 64 or blob[:4] != b"\x7fELF" or blob[4] != 2:
        return module_file, None

    e_shoff, = struct.unpack_from("<Q", blob, 40)
    e_shentsize, = struct.unpack_from("<H", blob, 58)
    e_shnum, = struct.unpack_from("<H", blob, 60)
    e_shstrndx, = struct.unpack_from("<H", blob, 62)
    if e_shentsize < 64 or e_shnum == 0:
        return module_file, None
    shstr_header = e_shoff + e_shstrndx * e_shentsize
    shstr_off, = struct.unpack_from("<Q", blob, shstr_header + 24)
    shstr_size, = struct.unpack_from("<Q", blob, shstr_header + 32)

    def section_name(name_off):
        start = shstr_off + name_off
        end = blob.find(b"\x00", start, shstr_off + shstr_size)
        if end < 0:
            return ""
        return blob[start:end].decode("ascii", "replace")

    # Sections that stay put still occupy [sh_addr, sh_addr + size). The
    # moved addresses have to begin above that, or a large .text covers them.
    floor = 0
    movable = []
    for index in range(e_shnum):
        off = e_shoff + index * e_shentsize
        name_off, _typ, flags, addr, _fileoff, size = struct.unpack_from(
            "<IIQQQQ", blob, off)
        if not (flags & 2):
            continue
        name = section_name(name_off)
        if name == ".text" or name not in bases:
            end = addr + size
            if end > floor:
                floor = end
            continue
        movable.append((off, size))
    if not movable:
        return module_file, None

    cursor = (floor + 0xFFFF) & ~0xFFFF
    if cursor < 0x10000:
        cursor = 0x10000
    for off, size in movable:
        struct.pack_into("<Q", blob, off + 16, cursor)
        step = (size + 0xFFFF) & ~0xFFFF
        if step == 0:
            step = 0x10000
        cursor += step

    out_dir = "/tmp/hello-debug-symbols"
    try:
        os.makedirs(out_dir, exist_ok=True)
        out = os.path.join(out_dir, os.path.basename(module_file))
        with open(out, "wb") as handle:
            handle.write(blob)
    except OSError:
        return module_file, None
    return out, "hello-debug: separated %d section addresses" % len(movable)
