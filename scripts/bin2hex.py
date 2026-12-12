#!/usr/bin/env python3
"""bin2hex.py —— 把 `objcopy -O binary` 的镜像转成存储器初始化文件。

用法::

    python3 scripts/bin2hex.py sw/build/main.bin sw/build/main.hex
    python3 scripts/bin2hex.py sw/build/main.bin sw/build/main.coe --coe

两种格式都按小端组字：字节 b0 b1 b2 b3 -> 0xb3b2b1b0。
第 0 个字对应 link.ld 里 RAM 的起始地址（0x0000_0000），
所以 RTL 直接 ``$readmemh("main.hex", mem)`` 即可。
"""

from __future__ import annotations

import struct
import sys


def load_words(path: str) -> tuple[list[int], int]:
    data = open(path, "rb").read()
    if len(data) % 4:
        data += b"\x00" * (4 - len(data) % 4)
    words = [struct.unpack_from("<I", data, i)[0] for i in range(0, len(data), 4)]
    return words, len(data)


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) < 2:
        print(__doc__)
        return 1

    src, dst = args[0], args[1]
    coe = "--coe" in sys.argv

    words, nbytes = load_words(src)

    with open(dst, "w", encoding="utf-8") as f:
        if coe:
            f.write("memory_initialization_radix=16;\n")
            f.write("memory_initialization_vector=\n")
            f.write(",\n".join(f"{w:08x}" for w in words))
            f.write(";\n")
        else:
            f.write("".join(f"{w:08x}\n" for w in words))

    depth = 1
    while depth < len(words):
        depth <<= 1

    print(f"[bin2hex] {nbytes} 字节, {len(words)} 个字 -> {dst}")
    print(f"[bin2hex] 存储器深度至少 {depth} 字（{depth * 4} 字节，取 2 的幂）")
    if nbytes > 32 * 1024:
        print("[bin2hex] 警告: 超过 32KB，超出流水线版本 RAM 预算")
    return 0


if __name__ == "__main__":
    sys.exit(main())
