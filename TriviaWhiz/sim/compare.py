#!/usr/bin/env python3
"""compare.py <mame folder> <simulation folder> [frames to look for the start]
Compares memory, colours and pictures frame by frame, then the order and the times of all port, question and sound writes."""
import gzip, sys, re
import numpy as np
M, S = sys.argv[1:3]
RND = (int(sys.argv[3], 16) if len(sys.argv) > 3 else 0x6681) - 0x6000
N = 7168
def ram(d):
    b = gzip.open(d + '/ram.gz').read(); a = np.frombuffer(b[:len(b) // N * N], np.uint8).reshape(-1, N).copy()
    a[:, RND:RND + 3] &= 0x7f          # bit 7 is MAME's random bit, the program does not use it
    return a
def log(d):
    f, w = [], {'q': [], 'ports': [], 'crtc': [], 'ay': [], 'other': [], 'all': []}
    for l in open(d + '/log.txt'):
        t = l.split()
        if t[0] == 'F': f.append(int(t[1])); continue
        if t[0] == 'W': w['all'].append((int(t[1]), t[2], t[3])); continue
        a = int(t[2], 16); k = 'ay' if t[0] == 'i' else 'q' if 0x4c00 <= a < 0x5c00 else 'crtc' if 0xe000 <= a < 0xe800 else 'ports' if 0xa000 <= a < 0xe000 else 'other'
        w[k].append((int(t[1]), t[2] if k != 'q' else t[2], t[3] if k != 'q' else ''))
    return f, w
a, b = ram(M), ram(S); fa, wa = log(M); fb, wb = log(S)
def start(w): return w['crtc'][-1][0] if False else w['crtc'][17][0]
ia = next(i for i, x in enumerate(fa) if x > start(wa)); ib = next(i for i, x in enumerate(fb) if x > start(wb))
off = ib - ia
print(f'first picture after the 6845 is set: MAME {ia} ours {ib}; {fa[ia]-start(wa)} and {fb[ib]-start(wb)} cycles later')
n = min(len(a), len(b) - off) - 1; i0 = max(ia, -off) + 1
for name, x, y in (('work RAM', 0, 0x780), ('stack', 0x780, 0x800), ('colours', 0x800, 0x1000), ('characters', 0x1000, 0x1800), ('palette', 0x1800, 0x1c00)):
    d = (a[i0:n, x:y] != b[i0 + off:n + off, x:y]).sum(1); bad = np.nonzero(d)[0]
    print(f'{name}: {len(d)-len(bad)} of {len(d)} frames equal' + (f', first {[(int(i)+i0, int(d[i])) for i in bad[:8]]}, most {d.max()}' if len(bad) else ''))
PIX = 131072
try:
    pa, pb = gzip.open(M + '/pix.gz'), gzip.open(S + '/pix.gz'); ev = int(open(S + '/every').read()); ok = bad = 0; diffs = []
    assert off % ev == 0 or ev == 1
    pal = np.array([[(p & 1), (p >> 1 & 1), (p >> 2 & 1)] for p in range(16)]) * np.array([[255 if p & 8 else 127] for p in range(16)])
    for _ in range(max(0, -off) // ev): pa.read(PIX * 4)
    for _ in range(max(0, off) // ev): pb.read(PIX)
    k = max(0, -off) // ev
    while True:
        x, y = pa.read(PIX * 4), pb.read(PIX)
        if len(x) < PIX * 4 or len(y) < PIX: break
        if k * ev > i0:
            u = np.frombuffer(x, np.uint8).reshape(-1, 4)[:, 2::-1]; v = pal[np.frombuffer(y, np.uint8) & 15]; d = int((u != v).any(1).sum())
            if d: diffs.append((k * ev, d))
            else: ok += 1
        k += 1
    print(f'pictures: {ok} of {ok+len(diffs)} equal' + (f', first {diffs[:8]}, most {max(d for _, d in diffs)}' if diffs else ''))
except FileNotFoundError: print('no pictures')
for k in wa:
    if k == 'all' and not (wa[k] and wb[k]): continue
    x, y = wa[k], wb[k]; m = min(len(x), len(y)); s = next((i for i in range(m) if x[i][1:] != y[i][1:]), m)
    if not m: print(f'{k}: {len(x)} and {len(y)} writes'); continue
    dt = np.array([(y[i][0] - start(wb)) - (x[i][0] - start(wa)) for i in range(s)]) if s else np.array([0])
    if k == 'all': print('every memory write, in thousands:', end=' ')
    print(f'{k}: first {s} of {len(x)} / {len(y)} writes equal, ours {dt.min()} to {dt.max()} cycles later' + ('' if s == m else f'; then MAME {x[s]} ours {y[s]} at {x[s][0]/2.5e6:.3f} s'))
