#!/usr/bin/env python3
"""mid_picture.py <set> <capture folder> <simulation prefix> frame [frame ...]: pictures that the program
changed while they were being drawn. MAME draws a picture from the memory at its end, the board and the core
line by line. MAME runs again and writes down each write in these frames; the picture circuit then draws the
memory as it was at each line, and each line of the core's picture has to be that of its own moment.
SCRIPT and FORCE as for the first run."""
import subprocess, sys
from lib import *
game, cap, sim = sys.argv[1:4]; frames = [int(x) for x in sys.argv[4:]]; out = sim + '_mid'
env = dict(os.environ, EVERY='100000', LAST=str(max(frames) + 3), WRITES=',' + ','.join(str(n) for n in frames) + ',')
subprocess.run([HERE + '/mame.sh', 'roms', game, out], env=env, check=True)
W = {}
for l in open(out + '/memwrites.txt'):
    f, t, a, d = l.split(); W.setdefault(int(f), []).append((float(t), int(a, 16), int(d, 16)))
LINE = 384 / 6e6; FRAME = 264 * LINE; good = 0
def draw(states):
    open(out + '/s', 'wb').write(states[0] + b''.join(states))
    subprocess.run([HERE + '/obj/tb', HERE + f'/roms/{game}.bin', '1', out + '/c', f'states={out}/s'], check=True, stdout=subprocess.DEVNULL)
    return [ppm(f'{out}/c_{i + 1:05d}.ppm') for i in range(len(states))]
def put(m, a, d):
    if a >= 0xa000: m[a - 0x8000] = d
    elif a == 6: m[0x4000] = d
    elif a >= 8: m[0x4001 + a - 8] = d
for n in frames:                    # memory of picture n = the dump of frame n, in the colours of then, and the writes since
    m = bytearray(open(f'{cap}/f{n:05d}.ram', 'rb').read()); m[0x2800:0x3000] = m[0x4004:0x4804]; del m[0x4004:]
    states, at, log, todo = [bytes(m)], [], [], sorted(W.get(n, []), key=lambda w: w[0])
    for line in range(-72, 192):     # from the start of the blanking
        end = n * FRAME + (line + 73) * LINE; new = False; before = bytes(m); w = []
        while todo and todo[0][0] < end: _, a, d = todo.pop(0); put(m, a, d); w.append((a, d)); new = True
        if new: states.append(bytes(m))
        at.append(len(states) - 1); log.append((before, w))
    pics = draw(states); core = ppm(f'{sim}_{n:05d}.ppm'); bad = []; fine = 0
    # sprites are read up to two lines ahead, and a write can fall inside the line
    match = lambda y, some: np.logical_or.reduce([(core[y] == p[y]).all(axis=1) for p in some]).all()
    for y in range(192):
        first, last = y + 69, min(y + 73, 263)
        if match(y, pics[at[first]:at[last] + 1]): continue
        steps = []                  # then after each single write: a colour is two of them, a sprite four
        for before, w in log[first:last + 1]:
            b = bytearray(before)
            for a, d in w: put(b, a, d); steps.append(bytes(b))
        if steps and match(y, draw(steps) + pics[at[first]:at[last] + 1]): fine += 1
        else: bad.append(y)
    good += not bad
    print(f'picture {n}: {len(states)} states, lines with a half-written colour or object: {fine}, lines not explained: {len(bad)} {bad[:8]}', flush=True)
print(f'{good} of {len(frames)} pictures equal line by line')
