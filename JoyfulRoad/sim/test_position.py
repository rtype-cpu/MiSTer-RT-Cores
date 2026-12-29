#!/usr/bin/env python3
"""Every H and V Position with Flip Screen off and on, on the whole board with a picture that stands still.
usage: test_position.py rom.bin memory.ram   (a .ram file as tb writes with near=)
No sync may touch the picture, and the picture has to be the same at every position, with Flip Screen its exact half turn."""
import os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
TB = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'obj', 'tb')
rom, ram = map(os.path.abspath, sys.argv[1:3])
tmp = tempfile.TemporaryDirectory()

def run(job):
    flip, v, h = job
    out = f'{tmp.name}/{flip}_{v}_{h}'
    text = subprocess.run([TB, rom, '3', out, f'state={ram}', f'flip={flip}', f'vadj={v}', f'hadj={h}', 'first=2'],
                          capture_output=True, text=True, check=True).stdout
    data = open(out + '_00002.ppm', 'rb').read()
    for e in ('_00002.ppm', '.s16', '.ay12'): os.remove(out + e)
    inside, begin, pulses, dots = re.search(r'syncs: (\d+) dots.*begins ([-\d.]+) lines.*, (\d+) pulses, (\d+) dots', text).groups()
    return job, int(inside), float(begin), int(pulses), int(dots), data[-320 * 240 * 3:]

jobs = [(f, v, h) for f in (0, 1) for v in range(16) for h in range(16)]
with ThreadPoolExecutor(os.cpu_count()) as pool: results = list(pool.map(run, jobs))
plain = next(r[5] for r in results if r[0] == (0, 0, 0))
turned = b''.join(plain[i:i + 3] for i in range(len(plain) - 3, -1, -3))
begin, bad = {}, 0
for (flip, v, h), inside, at, pulses, dots, pic in results:
    ok = not inside and pulses == 2 and dots == 2 * 4 * 474 and pic == (turned if flip else plain)
    bad += not ok
    begin.setdefault((flip, v), set()).add(at)
    if not ok: print(f'flip {flip} V {v - 16 * (v > 7)} H {h - 16 * (h > 7)}: {inside} dots of sync in the picture, {pulses} pulses, {dots} dots, picture {"right" if pic == (turned if flip else plain) else "WRONG"}')
print('V Position: lines from the end of the picture to the sync (lowest and highest over all H Positions), Flip Screen off and on')
for v in [*range(8, 16), *range(8)]: print(f'{v - 16 * (v > 7):+3d}', *(f'{min(begin[f, v]):.2f}-{max(begin[f, v]):.2f}' for f in (0, 1)))
print(f'{len(results)} runs, {bad} bad, {len(set(plain[i:i+3] for i in range(0, len(plain), 3)))} colours in the picture')
sys.exit(bad != 0)
