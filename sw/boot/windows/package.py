"""Cross-build the portable Windows edition from the existing Studio sources."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent
BOOT = HERE.parent
SW = BOOT.parent
sys.path.insert(0, str(BOOT))
from build import FLAGS
from install_gcc import SHA256, URL


def keep(path):
    name = path.split('/')[-1]
    if path == 'README.md' or path.startswith('distro-info/'):
        return True
    if path.startswith('bin/'):
        return (name.startswith('lib') and name.endswith('.dll') and path.count('/') == 1) or name in {
            f'riscv-none-elf-{tool}.exe' for tool in ('gcc', 'as', 'ld', 'objcopy', 'objdump', 'nm')}
    if path.startswith('libexec/gcc/'):
        return name.endswith('.dll') or name in ('cc1.exe','collect2.exe','lto-wrapper.exe')
    if path.startswith('lib/gcc/riscv-none-elf/15.2.0/'):
        return any(part in path for part in ('/rv32i/ilp32/', '/include/', '/include-fixed/')) or name == 'specs'
    if path.startswith('riscv-none-elf/bin/'):
        return name in ('as.exe','ld.exe','ld.bfd.exe','nm.exe','libzstd.dll')
    if path.startswith('riscv-none-elf/include/'):
        return '/c++/' not in path
    if path.startswith('riscv-none-elf/lib/rv32i/ilp32/'):
        return name.endswith(('.o','.specs')) or name in {
            'libnosys.a','libc_nano.a','libg_nano.a','libm_nano.a','libgloss_nano.a','libm.a','libc.a'}
    return path in ('riscv-none-elf/lib/nano.specs','riscv-none-elf/lib/nosys.specs')


def write_zip(folder, archive):
    def put(name, data):
        item = zipfile.ZipInfo(name)
        item.create_system = 3
        item.external_attr = 0o100644 << 16
        out.writestr(item, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)
    with zipfile.ZipFile(folder / 'runtime.zip', 'w') as out:
        with zipfile.ZipFile(archive) as source:
            for file in sorted(source.infolist(), key=lambda x: x.filename):
                path = file.filename.partition('/')[2]
                if not file.is_dir() and keep(path):
                    put('gcc/' + path, source.read(file))
        for file in sorted((BOOT / 'runtime').rglob('*')):
            if file.is_file() and file.suffix in ('.h','.c','.S','.ld'):
                put('sw/' + file.relative_to(SW).as_posix(), file.read_bytes())
        for name in ('board.h','uart.h','uart.c','syscalls.c'):
            put('sw/'+name, (SW / name).read_bytes())
        goroot = Path(subprocess.check_output(['go','env','GOROOT'], text=True).strip())
        put('licenses/Go-LICENSE.txt', (goroot / 'LICENSE').read_bytes())
        put('licenses/SOURCES.txt', (HERE / 'SOURCES.txt').read_bytes())


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('archive', type=Path, help='Official xPack Windows x64 ZIP from '+URL)
    args.add_argument('output', type=Path)
    opts = args.parse_args()
    digest = hashlib.sha256()
    with opts.archive.open('rb') as src:
        while block := src.read(1024*1024):
            digest.update(block)
    if digest.hexdigest() != SHA256:
        sys.exit('xPack archive SHA256 mismatch')
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        for src in HERE.glob('*.go'):
            shutil.copy(src,folder)
        write_zip(folder,opts.archive)
        for name in ('index.html','app.js','style.css','link.js','explorer.js','vm.js'):
            (folder / 'web').mkdir(exist_ok=True)
            shutil.copy(BOOT / 'web' / name,folder / 'web')
        cfg = dict(boot='\n'.join((BOOT/'boot.hex').read_text().splitlines()[:1024]),
                   examples={p.stem:p.read_text(encoding='utf-8') for p in sorted((BOOT/'examples').glob('*.c'))})
        (folder / 'config.json').write_text(json.dumps(cfg),encoding='utf-8')
        if FLAGS[-2:] != ['-I',str(SW)]:
            sys.exit('Review common flags after changes to build.py')
        flags = ','.join(json.dumps(f) for f in FLAGS[:-2])
        (folder / 'flags.go').write_text('package main\nvar commonFlags=[]string{'+flags+'}\n')
        (folder / 'go.mod').write_text('module rv32istudio\n\ngo 1.24\n')
        env = dict(os.environ, GOOS='windows', GOARCH='amd64', CGO_ENABLED='0', GOWORK='off', GOPROXY='off')
        subprocess.run(['go','vet','.'],cwd=folder,env=env,check=True)
        subprocess.run(['go','build','-trimpath','-buildvcs=false','-ldflags=-s -w',
                        '-o',str(opts.output.resolve()),'.'],cwd=folder,env=env,check=True)
        print(opts.output, opts.output.stat().st_size, hashlib.sha256(opts.output.read_bytes()).hexdigest())


if __name__ == '__main__':
    main()
