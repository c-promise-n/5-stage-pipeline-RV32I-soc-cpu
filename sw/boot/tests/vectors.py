"""Generate a UART stimulus transcript from the programs the IDE builds."""
import base64
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from build import ROOT, compile_image

def send(data):
    for b in data:
        print('%03x' % b)

def expect(data):
    for b in data:
        print('%03x' % (256+b))

def header(length,crc,id):
    send(b'L'+struct.pack('<III',length,crc,id))

def upload(name,id,lib='mini'):
    app = compile_image((ROOT/'examples'/name).read_text(),lib)
    data = base64.b64decode(app['bin'])
    header(len(data),app['crc'],id)
    expect(b'SEND\n')
    for start in range(0,len(data),512):
        if start: expect(b'NEXT\n')
        send(data[start:start+512])
    expect(b'READY\n')
    print('201')  # Arm the exit monitor for exactly one write.
    send(b'G')
    expect(b'RUN\n')

def done(id,status):
    # Non-UART opcode followed by the expected 32-bit exit register.
    print(f'200 {status:08x}')
    expect(f'\x1eEXIT 0x{id:08x} 0x{status:08x}\nRVBOOT1\n'.encode())

expect(b'RVBOOT1\n')
send(b'?')
expect(b'RVBOOT1\n')
header(24577,0,0)
expect(b'ERR SIZE\n')
header(4,0,0)
expect(b'SEND\n')
send(b'abcd')
expect(b'ERR CRC\n')
send(b'G')
expect(b'ERR STATE\n')
for id in (1,2):
    upload('hello.c',id)
    expect(b'Hello, RV32I!\ndata=7 bss=0\n')
    done(id,7)
for id,mode in enumerate(sys.argv[1:] or ['mini'],3):
    upload('add.c',id,mode)
    expect(b'Enter two integers: ')
    send(b'17 25\n')
    expect(b'17 + 25 = 42\n')
    done(id,0)
send(b'?')
expect(b'RVBOOT1\n')
upload('sort.c',9)
expect(b'Enter 6 integers:\n')
send(b'9 3 -2 8 1 4\n')
expect(b'Pass 1 | 3 -2 8 1 4 9\nPass 2 | -2 3 1 4 8 9\n')
for i in range(3,6):
    expect(f'Pass {i} | -2 1 3 4 8 9\n'.encode())
done(9,0)
# Exercise both display halves with nonzero, distinct digits.
upload('display.c',11)
done(11,0x12345678)
# Aborted upload must not leave a valid G target.
header(4,0,10)
expect(b'SEND\n')
send(b'ab')
expect(b'ERR TIME\n')
send(b'G?')
expect(b'ERR STATE\nRVBOOT1\n')
