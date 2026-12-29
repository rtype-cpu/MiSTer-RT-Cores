#!/usr/bin/env python3
"""text.py <ram.gz> : what the game writes on the picture (switch Orientation = Vertical), every change of some lines"""
import gzip, re, sys
from collections import Counter
def lines(r):
    out = []
    for x in range(64): out.append(''.join(chr((r[0x400 + row * 64 + x] & 63) + 32) for row in range(27, -1, -1)).strip())
    return out
if __name__ == '__main__':
    d = gzip.open(sys.argv[1]).read(); old = ''; key = re.compile(sys.argv[2] if len(sys.argv) > 2 else 'QUESTION  *[0-9]|CREDITS|GET READY|CORRECT|CATAGORY|PRESS|OVER|FINAL|GAME')
    for f in range(len(d) // 5120):
        t = ' / '.join(re.sub('  +', ' ', l) for l in lines(d[f * 5120:f * 5120 + 5120]) if key.search(l))
        if t != old: print(f, '%.1f s' % (f / 61.035), t); old = t
