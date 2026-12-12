#!/usr/bin/env python3
"""sw_size_check.py —— 检查软件镜像是否装得进 RAM 预算。

用法::

    python3 scripts/sw_size_check.py sw/build/main.elf --max 24576

只依赖标准库：直接解析 ELF32 的段表，统计所有 SHF_ALLOC 段
（PROGBITS + NOBITS），也就是"上电时占用的 RAM 字节数"。

为什么要有这个检查：newlib 的 printf 一项就是 12~18KB，
代码一超，现象是链接能过、上板后栈和堆叠在一起，随机跑飞。
把它放进 CI，超预算当场失败。
"""

from __future__ import annotations

import struct
import sys

SHT_PROGBITS = 1
SHT_NOBITS = 8
SHF_ALLOC = 0x2
SHF_WRITE = 0x1


def parse_elf32(path: str) -> tuple[list[tuple[str, int, int, int]], int]:
    data = open(path, "rb").read()
    if data[:4] != b"\x7fELF":
        raise SystemExit(f"{path}: 不是 ELF 文件")
    if data[4] != 1:
        raise SystemExit(f"{path}: 需要 ELF32（-mabi=ilp32）")
    if data[5] != 1:
        raise SystemExit(f"{path}: 需要小端 ELF")

    e_shoff = struct.unpack_from("<I", data, 32)[0]
    e_shentsize = struct.unpack_from("<H", data, 46)[0]
    e_shnum = struct.unpack_from("<H", data, 48)[0]
    e_shstrndx = struct.unpack_from("<H", data, 50)[0]

    def sh(i: int):
        off = e_shoff + i * e_shentsize
        name, typ, flags, addr, offset, size = struct.unpack_from("<IIIIII", data, off)
        return name, typ, flags, addr, offset, size

    str_off = sh(e_shstrndx)[4]

    def shname(idx: int) -> str:
        end = data.index(b"\x00", str_off + idx)
        return data[str_off + idx:end].decode("ascii", "replace")

    sections = []
    total = 0
    for i in range(e_shnum):
        name, typ, flags, addr, offset, size = sh(i)
        if not (flags & SHF_ALLOC):
            continue
        if typ not in (SHT_PROGBITS, SHT_NOBITS):
            continue
        sections.append((shname(name), addr, size, flags))
        total += size

    return sections, total


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args:
        print(__doc__)
        return 1
    path = args[0]

    limit = None
    for i, a in enumerate(sys.argv):
        if a == "--max" and i + 1 < len(sys.argv):
            limit = int(sys.argv[i + 1], 0)

    sections, total = parse_elf32(path)

    print(f"{'段':<16}{'地址':>12}{'大小':>10}  类型")
    print("-" * 52)
    for name, addr, size, flags in sections:
        kind = "BSS(NOLOAD)" if flags & SHF_WRITE and name.startswith(".bss") else \
               ("data" if flags & SHF_WRITE else "text/rodata")
        print(f"{name:<16}{addr:#012x}{size:>10}  {kind}")
    print("-" * 52)
    print(f"{'合计':<16}{'':>12}{total:>10}")

    if limit is not None:
        pct = 100.0 * total / limit if limit else 0.0
        print(f"预算 {limit} 字节，占用 {pct:.1f}%")
        if total > limit:
            print(f"错误: 超出预算 {total - limit} 字节。"
                  "请换更小的 printf、关掉 %f，或加大 RAM。")
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
