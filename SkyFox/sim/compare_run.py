#!/usr/bin/env python3
"""compare_run.py <capture folder> <simulation prefix>: whole runs from power-on.
Pictures, the program's memory and the bytes sent to the sound chips."""
import glob, sys
from lib import *
cap, sim = sys.argv[1:3]
R = lambda f: np.frombuffer(open(f, 'rb').read(), np.uint8)
core = {int(f[-9:-4]): f for f in glob.glob(sim + '_*.ram')}
def first(n, want):                 # MAME frame whose sprites and stars are those of the core's frame n
    for d in sorted(range(-4, 5), key=lambda d: abs(d - want)):
        f = f'{cap}/f{n + d:05d}.ram'
        if os.path.exists(f) and (R(f)[0x1000:0x1500] == R(core[n])[0x1000:0x1500]).all(): return d
offs = {}; mem = pic = np_ = 0; bad = []; wrong = []; want = 0
for n in sorted(core):
    d = first(n, want)
    if d is None: bad.append(n); continue
    if not os.path.exists(f'{cap}/f{n + d + 1:05d}.ram'): continue
    want = d; offs[d] = offs.get(d, 0) + 1
    # what was copied at the end of core frame n is shown in frame n + 1, with the star control of MAME's next frame
    a, b = R(core[n]), R(f'{cap}/f{n + d:05d}.ram'); mem += (a[:0x1000] == b[:0x1000]).mean() > 0.99
    p = f'{sim}_{n + 1:05d}.ppm'; q = f'{cap}/f{n + d:05d}.pix'
    if os.path.exists(p) and os.path.exists(q) and b[0x2000] == R(f'{cap}/f{n + d + 1:05d}.ram')[0x2000]:
        np_ += 1; e = (ppm(p) == mame_picture(q)).all(); pic += e
        if not e: wrong.append((n + 1, d, int((ppm(p) != mame_picture(q)).any(axis=2).sum())))
print(f'{len(core)} frames, sprites and stars equal in {len(core) - len(bad)} (frames apart: {offs}), first without: {bad[:5]}')
print(f'pictures equal {pic} of {np_} compared, not equal (frame, apart, dots): {wrong[:8]}')
def ym(f):
    r = {0: [], 1: []}
    for l in open(f):
        t = l.split()
        if len(t) == 4 and t[1][:2] == "ym": r[int(t[1][2])].append((float(t[0]), t[2], t[3]))
    return r
A, B = ym(cap + '/writes.txt'), ym(sim + '.log')
# The sound program silences the chips over and over until the first command, so the number of
# writes before the first note depends on microseconds: these are left out.
def notes(w):
    i = next((i for i, x in enumerate(w) if x[1] == '28' and int(x[2], 16) > 15), len(w)); t = w[max(0, i - 200):]
    return t[next((i for i, x in enumerate(t) if x[1][0] in '3456789abAB'), 0):]
import difflib
for c in (0, 1):
    a, b = notes(A[c]), notes(B[c])
    if not a or not b: print(f'YM2203 {c + 1}: no notes'); continue
    end = min(a[-1][0] - a[0][0], b[-1][0] - b[0][0]) + 1e-3
    a, b = [[x[1:] for x in l if x[0] - l[0][0] <= end] for l in (a, b)]
    first = next((i for i in range(min(len(a), len(b))) if a[i] != b[i]), min(len(a), len(b)))
    same = sum(m.size for m in difflib.SequenceMatcher(None, a, b, autojunk=False).get_matching_blocks())
    print(f'YM2203 {c + 1}: {end:.1f} s with notes, {len(a)} writes MAME, {len(b)} core, the first {first} equal, {same} equal in order')
