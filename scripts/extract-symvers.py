#!/usr/bin/env python3
"""Rebuild Module.symvers from the running WSL kernel image.

The stock Microsoft kernel is built with CONFIG_MODVERSIONS, and Ubuntu does
not ship its Module.symvers. The CRCs still live in the kernel image, in the
__kcrctab sections paired with __ksymtab. modpost needs those CRCs or insmod
rejects the module.
"""
import os
import struct
import subprocess
import sys
import tempfile


def die(msg):
    print(f"extract-symvers: {msg}", file=sys.stderr)
    sys.exit(1)


def parse_elf(data):
    if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
        die("vmlinux is not a little-endian ELF64")
    e_shoff, = struct.unpack_from("<Q", data, 40)
    e_shentsize, e_shnum, e_shstrndx = struct.unpack_from("<HHH", data, 58)
    if e_shoff == 0 or e_shnum == 0:
        die("vmlinux has no section headers")

    sections = []
    for i in range(e_shnum):
        off = e_shoff + i * e_shentsize
        name, _, _, addr, offset, size = struct.unpack_from("<IIQQQQ", data, off)
        sections.append({"name_off": name, "addr": addr, "offset": offset, "size": size})

    strtab = sections[e_shstrndx]
    for sec in sections:
        start = strtab["offset"] + sec["name_off"]
        end = data.index(b"\0", start)
        sec["name"] = data[start:end].decode()
    return sections


def va_to_off(sections, va):
    for sec in sections:
        if sec["size"] and sec["addr"] <= va < sec["addr"] + sec["size"]:
            return sec["offset"] + (va - sec["addr"])
    raise KeyError(va)


def read_cstr(data, off):
    end = data.index(b"\0", off)
    return data[off:end].decode()


def export_kind(section_name):
    if "gpl" in section_name:
        return "EXPORT_SYMBOL_GPL"
    return "EXPORT_SYMBOL"


def dump_table(data, sections, by_name, ksym_name, out_lines):
    ksym = by_name[ksym_name]
    kcrc_name = "__kcrctab" + ksym_name[len("__ksymtab"):]
    kcrc = by_name.get(kcrc_name)
    if kcrc is None:
        die(f"missing {kcrc_name} for {ksym_name}")
    if ksym["size"] % 12 != 0:
        die(f"{ksym_name} size {ksym['size']} is not a multiple of 12")
    count = ksym["size"] // 12
    if kcrc["size"] < count * 4:
        die(f"{kcrc_name} is too small for {count} symbols")

    kind = export_kind(ksym_name)
    for i in range(count):
        base = ksym["offset"] + i * 12
        field_va = ksym["addr"] + i * 12
        name_rel, ns_rel = struct.unpack_from("<ii", data, base + 4)
        name_va = field_va + 4 + name_rel
        ns_va = field_va + 8 + ns_rel
        name = read_cstr(data, va_to_off(sections, name_va))
        namespace = read_cstr(data, va_to_off(sections, ns_va))
        crc, = struct.unpack_from("<I", data, kcrc["offset"] + i * 4)
        out_lines.append(f"0x{crc:08x}\t{name}\tvmlinux\t{kind}\t{namespace}\n")
    return count


def extract_vmlinux(image, extractor):
    with tempfile.NamedTemporaryFile(prefix="vmlinux-", delete=False) as tmp:
        path = tmp.name
    try:
        proc = subprocess.run(
            [extractor, image],
            stdout=open(path, "wb"),
            stderr=subprocess.PIPE,
            check=False,
        )
        err = proc.stderr.decode(errors="replace")
        if proc.returncode != 0 or os.path.getsize(path) == 0:
            die(f"extract-vmlinux failed:\n{err}")
        print(err.strip(), file=sys.stderr)
        return path
    except Exception:
        os.unlink(path)
        raise


def main():
    if len(sys.argv) != 4:
        die("usage: extract-symvers.py <kernel-image> <Module.symvers> <extract-vmlinux>")
    image, output, extractor = sys.argv[1:]
    blob = open(image, "rb").read(4)
    extracted = None
    if blob != b"\x7fELF":
        extracted = extract_vmlinux(image, extractor)
        path = extracted
    else:
        path = image
    try:
        data = open(path, "rb").read()
        sections = parse_elf(data)
        by_name = {sec["name"]: sec for sec in sections}
        tables = sorted(
            name for name in by_name
            if name.startswith("__ksymtab") and name != "__ksymtab_strings"
        )
        if not tables:
            shown = [sec["name"] for sec in sections if "ksym" in sec["name"] or "crc" in sec["name"]]
            die("no __ksymtab sections. nearby: " + ", ".join(shown))
        lines = []
        total = 0
        for name in tables:
            total += dump_table(data, sections, by_name, name, lines)
        lines.sort(key=lambda line: line.split("\t")[1])
        with open(output, "w", newline="\n") as fh:
            fh.writelines(lines)
        names = {line.split("\t")[1] for line in lines}
        print(f"extract-symvers: {total} symbols from {len(tables)} tables -> {output}")
        for needed in ("module_layout", "_printk", "param_ops_charp"):
            print(f"  {needed}: {'yes' if needed in names else 'MISSING'}")
        if "module_layout" not in names:
            die("module_layout CRC not found; refusing to write a useless symvers")
    finally:
        if extracted:
            os.unlink(extracted)


if __name__ == "__main__":
    main()
