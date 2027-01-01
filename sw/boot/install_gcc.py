"""Optional local xPack installation for Windows x64. No registry or PATH changes."""
import hashlib
from pathlib import Path
import sys
import tempfile
import urllib.request
import zipfile

TOOLS = Path(__file__).resolve().parent / 'tools'
PACKAGE = 'xpack-riscv-none-elf-gcc-15.2.0-1-win32-x64.zip'
URL = 'https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/download/v15.2.0-1/' + PACKAGE
SHA256 = '85ef714dacd273b1dadf4af4892774520ac01915bfa6da816a56e7e41591e09e'


def install():
    TOOLS.mkdir(exist_ok=True)
    if list(TOOLS.glob('*/bin/riscv-none-elf-gcc.exe')):
        print('A compiler is already installed in tools.')
        return
    with tempfile.TemporaryDirectory(dir=TOOLS) as tmp:
        archive = TOOLS / PACKAGE
        if not archive.is_file():
            print('Downloading xPack for Windows x64 (444 MiB)...')
            archive = Path(tmp) / PACKAGE
            with urllib.request.urlopen(URL, timeout=90) as src, archive.open('wb') as out:
                while chunk := src.read(1024 * 1024):
                    out.write(chunk)
                    print(f'\r{out.tell() // 1048576} MiB', end='', flush=True)
            print()
        checksum = hashlib.sha256()
        with archive.open('rb') as src:
            while chunk := src.read(1024 * 1024):
                checksum.update(chunk)
        if checksum.hexdigest() != SHA256:
            raise ValueError('SHA256 mismatch. No files extracted.')
        print('SHA256 OK. Extracting...')
        dest = Path(tmp) / 'gcc'
        with zipfile.ZipFile(archive) as package:
            package.extractall(dest)
        compiler = next(dest.rglob('bin/riscv-none-elf-gcc.exe'), None)
        if compiler is None:
            raise ValueError('Compiler missing in archive')
        target = TOOLS / 'xpack-15.2.0-1'
        if target.exists():
            raise FileExistsError(target)
        compiler.parent.parent.rename(target)
        print('Installed. Run start.cmd to open RV32I Studio.')


if __name__ == '__main__':
    if sys.platform != 'win32':
        sys.exit('For Windows x64 only. On macOS/Linux, add RISC-V GCC to PATH.')
    try:
        install()
    except Exception as error:
        sys.exit(f'{error}\nManual download: {URL}\nPlace the ZIP in {TOOLS} and retry.')
