#!/usr/bin/env python3
"""readall.py image <rom image> <out>: same image with readall.z80 as the program | readall.py check <rom image> <log.txt or questions.bin>..."""
import os, sys
r = open(sys.argv[2], 'rb').read()
if sys.argv[1] == 'image':
    p = open(os.path.dirname(os.path.abspath(__file__)) + '/readall.z80', 'rb').read(); open(sys.argv[3], 'wb').write(r[:0x20000] + p.ljust(0x4000, b'\0') + r[0x24000:])
else:
    for f in sys.argv[3:]:
        q = open(f, 'rb').read() if f.endswith('.bin') else bytes(int(l.split()[3], 16) for l in open(f) if l[0] == 'm' and l.split()[2] == 'a000')
        n = min(len(q), 0x20000); print(f, len(q), 'bytes read,', sum(a == b for a, b in zip(q, r)), 'of', 0x20000, 'equal to the ROMs')
