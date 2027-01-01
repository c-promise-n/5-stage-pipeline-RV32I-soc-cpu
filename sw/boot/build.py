"""RV32I image builder. No shell, Make, or host execution of application code."""
import base64
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zlib

ROOT = Path(__file__).resolve().parent
SW = ROOT.parent
ARCH = ['-march=rv32i', '-mabi=ilp32']
FLAGS = ARCH + ['-Os', '-std=gnu11', '-ffreestanding', '-fno-builtin', '-fno-common',
                '-fno-stack-protector', '-ffunction-sections', '-fdata-sections',
                '-msmall-data-limit=0', '-Wall', '-Wextra', '-fdiagnostics-color=never',
                '-Wl,--gc-sections', '-Wl,--no-warn-rwx-segments', '-I', str(SW)]
PREFIXES = ['riscv-none-elf-', 'riscv64-unknown-elf-', 'riscv64-elf-', 'riscv32-unknown-elf-']


def tool_prefix():
    explicit = os.getenv('CROSS')
    if explicit:
        if shutil.which(explicit+'gcc'):
            return explicit
        raise RuntimeError('CROSS 指定的编译器不存在，请检查工具链路径。')
    for directory in (ROOT/'tools', ROOT):
        for exe in ('riscv-none-elf-gcc.exe', 'riscv-none-elf-gcc'):
            for candidate in sorted(directory.glob('*/bin/'+exe)):
                return str(candidate.with_name('riscv-none-elf-'))
    for name in PREFIXES:
        if shutil.which(name+'gcc'):
            return name
    raise RuntimeError('找不到 RISC-V GCC。请将 xPack 解压到 sw/boot/tools/ 或将 bin 加到 PATH。')


def run(args, cwd):
    result = subprocess.run(args, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            timeout=35, encoding='utf-8', errors='replace')
    if result.returncode:
        raise RuntimeError(result.stdout[-6000:] or 'Tool failed')
    return result.stdout


def compile_image(source=None, library='mini'):
    prefix = tool_prefix()
    loader = source is None
    with tempfile.TemporaryDirectory(prefix='rv32-') as tmp:
        flags = FLAGS.copy()
        if loader:
            files = [ROOT/'loader/start.S', ROOT/'loader/monitor.c']
            flags += ['-nostdlib', '-T', str(ROOT/'loader/link.ld')]
        else:
            Path(tmp, 'main.c').write_text(source, encoding='utf-8')
            files = [ROOT/'runtime/start.S', 'main.c']
            flags += ['-T', str(ROOT/'runtime/link.ld')]
            if library == 'nano':
                flags += ['-nostartfiles', '--specs=nano.specs', '--specs=nosys.specs',
                          '-DUART_BOOT_APP', '-DUSE_NEWLIB']
                files += [ROOT/'runtime/stdio.c', SW/'syscalls.c']
            elif library == 'mini':
                flags += ['-nostdlib', '-I', str(ROOT/'runtime/mini')]
                files += [ROOT/'runtime/mini/io.c']
            else:
                raise ValueError('Unknown library')
        files.append(SW/'uart.c')
        notes = run([prefix+'gcc', *flags, *map(str,files), '-lgcc', '-o', 'image.elf'], tmp)
        run([prefix+'objcopy', '-O', 'binary', 'image.elf', 'image.bin'], tmp)
        binary = Path(tmp, 'image.bin').read_bytes()
        if not 4 <= len(binary) <= (3072 if loader else 24576):
            raise ValueError('Binary exceeds available RAM')
        if loader:
            return binary
        symbols = run([prefix+'nm', 'image.elf'],tmp)
        heap = next(int(s.split()[0],16) for s in symbols.splitlines() if s.endswith(' __heap_start'))
        return dict(bin=base64.b64encode(binary).decode(), size=len(binary),
                    crc=zlib.crc32(binary), ram=heap-4096, notes=notes[-4000:],
                    asm=run([prefix+'objdump','-d','image.elf'],tmp))


if __name__ == '__main__':
    if sys.argv[1:] != ['loader']:
        sys.exit('Usage: python build.py loader')
    image = compile_image()
    data = image.ljust(32768,b'\0')
    (ROOT/'boot.hex').write_bytes(''.join(data[i:i+4][::-1].hex()+'\n'
                                        for i in range(0,len(data),4)).encode('ascii'))
    print(f'Bootloader: {len(image)} bytes, boot.hex: 8192 words')
