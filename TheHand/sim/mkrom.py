#!/usr/bin/env python3
"""mkrom.py zipdir set out: builds the image that the .mra makes."""
import sys, zipfile, os
d, s, out = sys.argv[1:4]
z = [zipfile.ZipFile(p) for p in (f'{d}/{s}.zip', f'{d}/thehand.zip') if os.path.exists(p)]
def rd(n):
    for f in z:
        for m in f.namelist():
            if m == n or (s != 'thehand' and m == f'{s}/{n}'): return f.read(m)
    raise SystemExit('missing ' + n)
H = s == 'thehand'
P = ['hand6.bin','hand5.bin','hand4.bin','gb-03.bin'] if H else ['gb-06.bin','gb-05.bin','gb-04.bin','gb-03.bin']
b  = b''.join(rd(n) for n in P) + rd('hand12.bin' if H else 'gb-12.bin') + rd('gb-11.bin')
b += rd('hand1.bin' if H else 'gb-01.bin') + rd('gb-02.bin')
b += rd('prom.1a').ljust(0x100, b'\xff') + rd('prom.4c').ljust(0xF00, b'\xff')
b += b''.join(rd(n) for n in ['gb-10.bin','gb-09.bin','gb-08.bin','hand7.bin' if H else 'gb-07.bin'])
assert len(b) == 0xC000, hex(len(b))
open(out, 'wb').write(b)
