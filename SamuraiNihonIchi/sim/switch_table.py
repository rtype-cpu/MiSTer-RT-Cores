#!/usr/bin/env python3
"""switch_table.py <output folder of run_all.sh> <set>     values of the switches in dips0 to dips7, and what the program made of them"""
import os, sys
out, s = sys.argv[1:3]; sim = os.path.dirname(os.path.abspath(__file__))
B = {'m660': (('credits', 0x238, 600), ('lives', 0x205, 600), ('bonus', 0x23F, 600), ('bits 4-5', 0x204, 600), ('bit 6', 0x240, 600)),
     }.get('m660' if s in ('m660b', 'm660j', 'alphaxz', 'the26thz') else s, (('credits', 0, 600), ('after start', 0, 720), ('cabinet', 9, 600), ('lives', 7, 600), ('bonus', 8, 600), ('lives left', 0xC, 720)))
def core(i, a, k, want):                                      # the core may be a picture earlier or later
    v = [open(f, 'rb').read()[a] for f in (f'{out}/core/{s}_dips{i}_{j:05d}.ram' for j in (k, k + 1, k - 1)) if os.path.exists(f)]
    return want if want in v else v[0] if v else -1
print(f'{s}: from the work memory, in hex, MAME/core'); print('run    DSW1 DSW2  ' + '  '.join(f'{n} ({a:03X})' for n, a, _ in B)); bad = 0
for i in range(8):
    d = dict(l.split()[1:3] for l in open(f'{sim}/scripts/dips{i}.txt') if l.startswith('0 dsw')); r = []
    for n, a, k in B:
        m = open(f'{out}/mame/{s}/dips{i}/f{k:05d}_ram.bin', 'rb').read()[a]; c = core(i, a, k, m); bad += c != m; r.append(f'{m:02x}/{c:02x}'.ljust(len(n) + 6))
    print(f'dips{i}  {d["dsw1"][2:]}   {d["dsw2"][2:]}    ' + '  '.join(r))
print('all equal' if not bad else f'{bad} VALUES DIFFER')
