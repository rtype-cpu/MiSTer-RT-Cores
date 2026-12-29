#!/usr/bin/env python3
"""compare.py <mame folder> <simulation folder> [every n-th picture]
Compares memory and pictures frame by frame, then the order and the times of all writes to the ports."""
import gzip, sys
import numpy as np
M, S = sys.argv[1:3]; ev = int(sys.argv[3]) if len(sys.argv) > 3 else 1
N = 5120
def ram(d): b = gzip.open(d + '/ram.gz').read(); return np.frombuffer(b[:len(b) // N * N], np.uint8).reshape(-1, N)
mv = []                                    # ours: changes of the picture memory since the last picture
def log(d):
    f, w, n = [], [], []; mv.clear()
    for l in open(d + '/log.txt'):
        t = l.split()
        if len(t) < 2: continue
        if t[0] == 'F': f.append(int(t[1])); mv.append(int(t[3]))
        elif t[0] in 'HAR': pass
        elif t[0] == 'N': n.append(int(t[1]))
        else: w.append((int(t[1]), t[2], t[3]))
    return f, w, n
a, b = ram(M), ram(S); fa, wa, na = log(M); fb, wb, nb = log(S)
t0 = wb[0][0] - wa[0][0]
print(f'first write: MAME {wa[0]} ours {wb[0]}; first pictures MAME {fa[:3]} ours {fb[:3]}')
n = min(len(a), len(b)); bad_any = np.zeros(n, bool)
for name, x, y in (('RAM', 0, 0x3c0), ('stack', 0x3c0, 0x400), ('upper layer', 0x400, 0xc00), ('lower layer', 0xc00, 0x1400)):
    d = (a[:n, x:y] != b[:n, x:y]).sum(1); d[:2] = 0; bad = np.nonzero(d)[0]
    if x >= 0x400: bad_any |= d > 0
    print(f'{name}: {n-len(bad)} of {n} frames equal' + (f', first {[(int(i), int(d[i])) for i in bad[:8]]}, most {d.max()}' if len(bad) else ''))
P = 288 * 224
try:
    pa, pb = gzip.open(M + '/pix.gz'), gzip.open(S + '/pix.gz'); ok = neither = turned = 0; old = None; diffs = []; k = 0
    q = np.zeros(256, np.uint8); q[[83, 172, 255]] = 1, 2, 3; cols = set()
    while True:
        x, y = pa.read(P * 4), pb.read(288 * 224)
        if len(x) < P * 4 or len(y) < 288 * 224: break
        u = np.frombuffer(x, np.uint8).reshape(224, 288, 4); cols |= set(np.unique(u[..., :3]).tolist())
        v = q[u[..., 2]] << 4 | q[u[..., 1]] << 2 | q[u[..., 0]]; o = np.frombuffer(y, np.uint8).reshape(224, 288); e = v != o; d = int(e.sum())
        if d and old is not None and ev == 1: e2 = int((e & (old != o)).sum()); neither += e2 > 0; worst = e2
        old = v
        if d and (v[:, :16] == o[:, :16]).all() and (v[:, 272:] == o[:, 272:]).all() and (v[:, 18:270] == o[:, 17:269]).all(): turned += 1; k += 1; continue   # MAME: turned picture one dot off
        if d: diffs.append((k * ev, d))
        else: ok += 1
        k += 1
    moving = [(f, d) for f, d in diffs if mv[f]]
    print(f'pictures: {ok} of {ok+len(diffs)+turned} equal, {turned} turned and equal but for one dot of shift' + (f', {len(moving)} of the others change while they are drawn; rest {[i for i in diffs if i not in moving][:8]}; most {max(d for _, d in diffs)}' if diffs else '') + f'; {neither} pictures have a dot that is neither in this nor in the last picture of MAME; levels in MAME {sorted(cols)}')
except FileNotFoundError: print('no pictures')
m = min(len(wa), len(wb)); s = next((i for i in range(m) if wa[i][1:] != wb[i][1:]), m)
dt = np.array([wb[i][0] - wa[i][0] - t0 for i in range(s)] or [0])
print(f'port and sound writes: first {s} of {len(wa)} / {len(wb)} equal, ours {dt.min()} to {dt.max()} cycles later' + ('' if s == m else f'; then MAME {wa[s]} ours {wb[s]} at {wa[s][0]/3e6:.3f} s'))
print(f'coins (NMI): {len(na)} / {len(nb)}', [y - x - t0 for x, y in zip(na, nb)][:12])
