#!/usr/bin/env python3
"""questions.py <rom image> [word]: unpacks every question the way the program does (1DC6, 1E9F, 1F17, 1F43) and prints those with that word"""
import sys
d = open(sys.argv[1], 'rb').read()[:0x20000]; key = sys.argv[2] if len(sys.argv) > 2 else None; total = 0
for c in range(4):
    b = d[c * 0x8000:c * 0x8000 + 0x8000]; w = lambda a: b[a] | b[a + 1] << 8
    lens, words, count = w(4) & 0x7FFF, w(6) & 0x7FFF, w(8)
    def word(i): p = words + sum(b[lens:lens + i]); return b[p:p + b[lens + i]].decode('latin1'), p
    p = 0x30; n = 0
    while n < count:
        l = b[p]; q = b[p + 1:p + l]; s = ''; i = 0; at = []
        while i < len(q):
            t = q[i]
            if t >= 0x60 or t < 0x1E:
                k = t - 0x60 if t >= 0x60 else (t << 8 | q[i + 1]) - 0x60
                i += t < 0x1E; x, a = word(k); s += x + ' '; at.append((k, hex(c * 0x8000 + a), x))
            else: s += {0x1E: ' / ', 0x1F: ' ~ '}.get(t, chr(t))
            i += 1
        if key and key in s: print(f'category {c} question {n} at {c * 0x8000 + p:05x}, {l} bytes: {s}\n   {[a for a in at if key in a[2]]} raw {b[p:p + l].hex()}')
        p += l; n += 1
    print(f'category {c}: {b[16 if 0 else 10:48]!r}'[:60], count, 'questions, end', hex(p), 'length table', hex(lens), 'words', hex(words)); total += count
print(total, 'questions')
