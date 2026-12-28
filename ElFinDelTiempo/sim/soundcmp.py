#!/usr/bin/env python3
# soundcmp.py <folder with log.txt.gz and f.log.gz>: writes of the sound program to its two sound chips, core against MAME
import gzip, sys, collections
def rd(p): return [(int(x[1]), x[2], int(x[3], 16)) for x in (l.split() for l in gzip.open(p, 'rt')) if len(x) == 4 and x[0] == 's']
for d in sys.argv[1:]:
    m, o = rd(d + '/log.txt.gz'), rd(d + '/f.log.gz'); n = min(len(m), len(o)); C = 3072000
    order = sum(a[1] == b[1] for a, b in zip(m, o)); eq = sum(a[1:] == b[1:] for a, b in zip(m, o))
    k = collections.Counter((a[1], b[1], a[2] ^ b[2], ) for a, b in zip(m, o) if a[1:] != b[1:])
    sel, port, other = None, 0, 0                  # differences in register 15 of the first chip (port B), bit 1 only
    for a, b in zip(m, o):
        if a[1] == '9200': sel = a[2]
        if a[1:] != b[1:]:
            if a[1] == b[1] == '9000' and sel == 15 and a[2] ^ b[2] == 2: port += 1
            else: other += 1; other == 1 and print('  other', a, b)
    f = next((i for i, (a, b) in enumerate(zip(m, o)) if a[1:] != b[1:]), None); t = [b[0] - a[0] for a, b in zip(m, o)]
    print(f"{d}: core {len(o)}, MAME {len(m)}; same chip and order {order}, equal {eq}; port B bit 1 only {port}, any other {other}")
    print(f"  time {min(t)} to {max(t)} clocks of 3.072 MHz; stretch {m[0][0]/C:.1f} to {m[-1][0]/C:.1f} s; first difference", None if f is None else (f, round(m[f][0]/C, 3), hex(m[f][2]), hex(o[f][2])), dict(k))
