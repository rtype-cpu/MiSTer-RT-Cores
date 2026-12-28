#!/usr/bin/env python3
"""compare_run.py <ROM image> <mame folder> <simulation prefix>: pictures, memory and
the writes to the sound chip and outputs of a run with rate=1. The board shows the
sprites one picture later than MAME, so MAME's pictures are drawn again from its
memory (model.py) with the sprites of the picture before. Before that the drawing
itself is checked against MAME's own pictures."""
import difflib, glob, os, re, sys
import numpy as np
from model import Model
image, cap, sim = sys.argv[1:4]
model = Model(image); rd = lambda f: open(f, 'rb').read()
n = same = during = ns = other = drawn = 0; bad = []; mem = []
for f in sorted(glob.glob(cap + '/f*.pix')):
    k = int(re.search(r'f(\d+)\.pix', f)[1]); g = f'{sim}_{k:05d}.rgb'
    if not os.path.exists(g): continue
    x = rd(f[:-3] + 'ram'); before = rd(f'{cap}/f{k-1:05d}.ram')
    y = bytearray(x); y[0x1000:0x1400] = rd(f[:-3] + 'pal')
    a = np.fromfile(f, np.uint8).reshape(224, 256, 4)[..., 2::-1]; drawn += bool((a == model.draw(bytes(y), turn=False)).all())
    b = np.fromfile(g, np.uint8).reshape(224, 256, 3); d = int((model.draw(x, before) != b).any(-1).sum())
    n += 1; same += d == 0
    if d:                               # changed while it was on the screen: every dot must be from before or after
        ok = np.zeros((224, 256), bool)
        for i in range(8):
            z = bytearray(x)
            for j, (lo, hi) in enumerate(((0, 0x1000), (0x1000, 0x1400), (0x1600, 0x1701))):
                if i >> j & 1: z[lo:hi] = before[lo:hi]
            ok |= (model.draw(bytes(z), before) == b).all(-1)
        during += ok.all(); bad.append((k, d, int((~ok).sum())))
    if os.path.exists(g[:-3] + 'ram'):
        p, q = (np.frombuffer(z, np.uint8).copy() for z in (x, rd(g[:-3] + 'ram')))
        p[0x1400:0x1800] = q[0x1400:0x1800] = 0; e = np.where(p != q)[0]; ns += len(e) == 0; e = e[e >> 8 != 0x3D]; other += len(e) == 0
        if len(e): mem.append((k, len(e), hex(0xC000 + e[0])))
print(f'{same} of {n} pictures equal, {during} more changed while on the screen, {ns} memory dumps equal, {other} equal outside the stack (FDxx), drawing check {drawn} of {n}')
if bad: print('  pictures that differ (number, dots, dots not explained by a change on the screen):', bad[:12])
if mem: print('  memory that differs (number, bytes, first):', mem[:12])
def writes(f):
    r = {}
    for l in open(f):
        t = l.split()
        if len(t) < 3: continue          # the run is still going
        k = 'ym timers' if t[1] in ('ym_10', 'ym_11', 'ym_12', 'ym_14') else re.sub('_.*', '', t[1])
        w = r.setdefault(k, []); x = t[1] + ' ' + t[2]
        if k != 'ym timers' or not w or w[-1][1] != x: w.append((float(t[0]), x))      # how often it repeats 0F depends on the timer
    return r
A, B = writes(cap + '/writes.log'), writes(sim + '.log')
end = min(max(w[-1][0] for w in x.values()) for x in (A, B))
# The sound program misses a tick now and then when both timers of the YM2151 end together.
# MAME and jt51 start the timers a few microseconds apart, so other ticks are missed. So
# each voice's list of writes is compared by its content and not by the time.
voices = [{}, {}]
for r, w in zip(voices, (A, B)):
    for t, x in w.pop('ym', []):
        k, v = x[3:].split(); a = int(k, 16)
        if t < end - .05: r.setdefault((int(v, 16) if a == 8 else a) & 7 if a == 8 or a >= 32 else 'all', []).append(x)
same = total = 0; keys = [0, 0]
for k in voices[0].keys() | voices[1].keys():
    a, b = (r.get(k, []) for r in voices); total += max(len(a), len(b))
    same += sum(m.size for m in difflib.SequenceMatcher(None, a, b, False).get_matching_blocks())
    for i, z in enumerate((a, b)): keys[i] += sum(x.startswith('ym_08') and int(x[6:], 16) > 7 for x in z)
if total: print(f'  sound chip: {same} of {total} writes the same for each voice, notes started: MAME {keys[0]}, core {keys[1]}')
for r in ('out', 'scr06', 'scr17'):        # what the game wrote during each picture
    a, b = ({}, {})
    for z, w in ((a, A), (b, B)):
        for t, x in w.get(r, []): z.setdefault(int(t * 60), []).append(x)
    last = int(end * 60) - 1; ok = sum(a.get(i) == b.get(i) for i in range(last))
    print(f'  {r}: {sum(len(v) for k, v in b.items() if k < last)} writes, the same in {ok} of {last} pictures' +
          (f', others: {[i for i in range(last) if a.get(i) != b.get(i)][:10]}' if ok < last else ''))
