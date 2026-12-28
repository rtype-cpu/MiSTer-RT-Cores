#!/usr/bin/env python3
"""fixrandom.py zips images out [gap]: test copies with repeatable random numbers.

The program takes random numbers from the processor's R register, which counts
instructions, so whole games drift apart unless both sides are cycle for cycle
the same. Here LD A,R (ED 5F) becomes RST 38, which steps a small random number
in an unused byte of RAM (8F90).
With "gap" the sound program reads and clears a command without being interrupted.
The original loses a command that arrives in between, which depends on a few microseconds.
Writes out/zips/ddayjlc.zip for MAME and out/img/<set>.bin for the simulation."""
import os, sys, zipfile
zips, imgs, out = sys.argv[1:4]; gap = 'gap' in sys.argv[4:]
READ = bytes.fromhex('ed5b0020210000220020')       # ld de,(2000); ld hl,0; ld (2000),hl
def close(b):
    if not gap or b.count(READ) != 1: return b
    assert not any(b[8:0x38]); b = b.replace(READ, b'\xcf' + bytes(9)); print('gap closed')
    return b[:8] + b'\xf3' + READ + b'\xfb\xc9' + b[21:]
STEP = bytes.fromhex('e521908f7e07c63577e1c9')     # push hl; ld hl,8f90; ld a,(hl); rlca; add a,35; ld (hl),a; pop hl; ret
def fix(b, first):
    n = b.count(b'\xed\x5f'); b = b.replace(b'\xed\x5f', b'\xff\x00')
    if first: assert not any(b[0x38:0x66]); b = b[:0x38] + STEP + b[0x38 + len(STEP):]
    return b, n
os.makedirs(out + '/zips', exist_ok=True); os.makedirs(out + '/img', exist_ok=True)
with zipfile.ZipFile(zips + '/ddayjlc.zip') as z, zipfile.ZipFile(out + '/zips/ddayjlc.zip', 'w') as o:
    for i in z.infolist():
        if not i.file_size: continue
        b = z.read(i); k = os.path.basename(i.filename)
        if k in ('1', '1a', '2', '3', '4'): b, n = fix(b, k[0] == '1'); print(k, n, 'places')
        o.writestr(i.filename, close(b))
for s in ('ddayjlc', 'ddayjlca'):
    r = open(f'{imgs}/{s}.bin', 'rb').read()
    open(f'{out}/img/{s}.bin', 'wb').write(b''.join(fix(r[a:a + 0x2000], a == 0)[0] for a in range(0, 0x8000, 0x2000)) + r[0x8000:0x14000] + close(r[0x14000:0x16000]) + r[0x16000:])
