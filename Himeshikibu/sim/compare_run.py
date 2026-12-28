#!/usr/bin/env python3
"""compare_run.py <capture folder, every frame> <simulation prefix> [rom image]: whole runs from power-on.
Pictures, the program's memory, the writes to the ports and to the sound chip."""
import glob, itertools, subprocess, sys
from lib import *
cap, sim = sys.argv[1:3]; rom = sys.argv[3] if len(sys.argv) > 3 else None
R = lambda f: np.frombuffer(open(f, 'rb').read(), np.uint8)
core = {int(f[-9:-4]): f for f in glob.glob(sim + '_[0-9]*.ram')}
def seen(b): return np.concatenate([b[0x2000:0x2160], b[0x3000:0x4004]])     # sprites, background, port, scroll
def first(n, want):                 # MAME frame whose sprites and background are those of the core's frame n
    a = seen(R(core[n]))
    for d in sorted(range(-40, 41), key=lambda d: abs(d - want)):
        f = f'{cap}/f{n + d:05d}.ram'
        if os.path.exists(f) and (seen(R(f)) == a).all(): return d
offs = {}; mem = pic = np_ = fade = mixed = 0; bad = []; pbad = []; want = 0
for n in sorted(core)[2:]:
    if not os.path.exists(f'{cap}/f{n + 41:05d}.ram'): continue
    d = first(n, want)
    if d is None: bad.append(n); continue
    want = d; offs[d] = offs.get(d, 0) + 1
    a, b = R(core[n]), R(f'{cap}/f{n + d:05d}.ram'); mem += (a[:0x2000] == b[:0x2000]).mean() > 0.99
    p = f'{sim}_{n:05d}.ppm'; q = f'{cap}/f{n + d:05d}.pix'
    if (b[0x2800:0x3000] != b[0x4004:0x4804]).any() or (a[0x2800:0x3000] != b[0x4004:0x4804]).any(): fade += 1; continue   # colours just changing
    np_ += 1; same = (ppm(p) == mame_picture(q)).all(); pic += same
    if not same:                    # an object being redrawn: every dot is that of this picture or of the one before or after
        c = ppm(p); near = [(c == mame_picture(f'{cap}/f{n + d + e:05d}.pix')).all(axis=2) for e in (-1, 0, 1)]
        ok = np.logical_or.reduce(near).all(); mixed += ok; pbad.append((n, int((~near[1]).sum()), 'mixed' if ok else 'OTHER'))
print(f'{len(core)} frames, sprites and background equal in {len(core) - len(bad)} (frames apart: {offs}), without: {len(bad)} {bad[:8]}')
print(f'work memory at least 99% equal in {mem}; pictures equal {pic} of {np_} compared, {fade} left out in fades')
# The rest: the program changed sprites, background or colours while the picture was being drawn. The core draws
# from the memory of that moment, MAME from that of the end. So redraw the picture from every mix of the old
# and the new sprites, background and colours: each dot has to be that of one of these mixes.
todo = [i for i, x in enumerate(pbad) if x[2] == 'OTHER' and x[0] - 1 in core]
if rom and todo:
    parts = [(0x2000, 0x2160)], [(0x3000, 0x4004)], [(0x2800, 0x3000)]; st = []
    for i in todo:
        old, new = R(core[pbad[i][0] - 1]), R(core[pbad[i][0]])
        for mix in itertools.product((0, 1), repeat=3):
            b = new.copy()
            for use_old, part in zip(mix, parts):
                for x, y in part:
                    if use_old: b[x:y] = old[x:y]
            st.append(b.tobytes())
    open(sim + '.states', 'wb').write(st[0] + b''.join(st))
    subprocess.run([HERE + '/obj/tb', rom, '1', sim + '_mix', 'states=' + sim + '.states'], check=True, stdout=subprocess.DEVNULL)
    for j, i in enumerate(todo):
        n = pbad[i][0]; c = ppm(core[n][:-3] + 'ppm')
        hit = np.logical_or.reduce([(c == ppm(f'{sim}_mix_{8 * j + k + 1:05d}.ppm')).all(axis=2) for k in range(8)])
        if hit.all(): pbad[i] = (n, pbad[i][1], 'mixed'); mixed += 1
        else: pbad[i] = (n, pbad[i][1], f'OTHER {int((~hit).sum())} dots left')
print(f'the {len(pbad)} others: {mixed} are the old and the new contents mixed; frame, dots, kind: {pbad}')
def ev(f):
    r = {'port': [], 'ym': []}
    for l in open(f):
        t = l.split()
        if len(t) == 4: r['ym'].append((float(t[0]), t[2], t[3]))
        elif len(t) == 5: r['port'].append((float(t[0]), t[3], t[4]))
    return r
A, B = ev(cap + '/writes.txt'), ev(sim + '.log')
for c in ('port', 'ym'):
    a, b = [x[1:] for x in A[c]], [x[1:] for x in B[c]]; m = min(len(a), len(b)); s = next((i for i in range(m) if a[i] != b[i]), m)
    t = f', last of them at {A[c][s - 1][0]:.3f} s (core {B[c][s - 1][0]:.3f} s)' if s else ''
    print(f'{c}: first {s} of {m} writes equal{t}')
