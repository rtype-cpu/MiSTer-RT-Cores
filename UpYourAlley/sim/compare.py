#!/usr/bin/env python3
"""compare.py <mame folder> <simulation folder> [pix] [ram]: memories, pictures, writes to the ports, sound"""
import gzip, sys, os, wave
import numpy as np
M, S = sys.argv[1:3]; pe = int(sys.argv[3]) if len(sys.argv) > 3 else 1; re_ = int(sys.argv[4]) if len(sys.argv) > 4 else 1
def log(d):
    f, w = [], []
    for l in open(d + '/log.txt'):
        t = l.split()
        if t[0] == 'F': f.append((int(t[1]), t[3:]))
        elif t[0] in 'ms' and len(t) == 4: w.append((int(t[1]), t[0] + t[2], t[3]))
    return f, w
fa, wa = log(M); fb, wb = log(S)
secs = [('master RAM', 0, 4096), ('slave RAM', 4096, 8192), ('battery RAM', 8192, 24576), ('palette', 24576, 25600), ('picture memory', 25600, 91136)]
NA, NB = 91136, 91136 + 128
if re_:
    a, b = gzip.open(M + '/ram.gz'), gzip.open(S + '/ram.gz'); k = 0; bad = {s[0]: [] for s in secs}; where = {}
    while True:
        x, y = a.read(NA), b.read(NB)
        if len(x) < NA or len(y) < NB: break
        x, y = np.frombuffer(x, np.uint8), np.frombuffer(y, np.uint8)[:NA]
        if k > 1:
            for s, p, q in secs:
                d = np.nonzero(x[p:q] != y[p:q])[0]
                if len(d):
                    bad[s].append((k * re_, len(d)))
                    for i in d[:50]: where.setdefault(s, {}).setdefault(int(i), 0); where[s][int(i)] += 1
        k += 1
    for s, p, q in secs:
        t = bad[s]; print(f'{s}: {k-2-len(t)} of {k-2} equal' + (f'; first {t[:6]}, last {t[-1]}, most {max(n for _, n in t)}; places ' + ' '.join('%04x:%d' % i for i in sorted(where[s].items(), key=lambda i: -i[1])[:10]) if t else ''))
if pe:
    lut = np.zeros((256, 3), np.uint8); i = np.arange(256); p3 = lambda v: (v << 5 | v << 2 | v >> 1) & 255; p2 = lambda v: v * 85
    lut[:, 2], lut[:, 1], lut[:, 0] = p3(i & 7), p3(i >> 3 & 7), p2(i >> 6)
    a, b = gzip.open(M + '/pix.gz'), gzip.open(S + '/pix.gz'); P = 320 * 240; k = ok = 0; old = None; diffs = []; neither = []
    while True:
        x, y = a.read(P * 4), b.read(P)
        if len(x) < P * 4 or len(y) < P: break
        x = np.frombuffer(x, np.uint8).reshape(-1, 4)[:, :3]; y = lut[np.frombuffer(y, np.uint8)]
        e = (x != y).any(1)
        if e.any():
            diffs.append((k * pe, int(e.sum())))
            if old is not None and pe == 1:
                n = int((e & (y != old).any(1)).sum())
                if n: neither.append((k, n))
        else: ok += 1
        old = x; k += 1
    print(f'pictures: {ok} of {k} equal' + (f'; first {diffs[:6]}, last {diffs[-1]}, most {max(d for _, d in diffs)}; {len(neither)} with dots that are neither in this nor in the last picture of MAME {neither[:6]}' if diffs else ''))
m = min(len(wa), len(wb)); s = next((i for i in range(m) if wa[i][1:] != wb[i][1:]), m); t0 = wb[0][0] - wa[0][0]
dt = np.array([wb[i][0] - wa[i][0] for i in range(s)] or [0]) / 14.31818
print(f'port writes: {s} of {len(wa)} / {len(wb)} equal, ours {dt.min():.1f} to {dt.max():.1f} us later' + ('' if s == m else f'; then MAME {wa[s]} ours {wb[s]} in picture {wa[s][0] / 217088:.1f}'))
if s < m: print('   ', wa[s-2:s+4], '\n   ', wb[s-2:s+4])
pa, pb_ = {}, {}
for w, p in ((wa, pa), (wb, pb_)):
    for x in w: p.setdefault(x[1], []).append(x[2])
print('port by port:', ' '.join(f'{q[1:] if q[0] == "m" else q}:{len(pa.get(q, []))}' + ('=' if pa.get(q) == pb_.get(q) else f'/{len(pb_.get(q, []))}(first {next((i for i, (x, y) in enumerate(zip(pa.get(q, []), pb_.get(q, []))) if x != y), "end")})') for q in sorted(set(pa) | set(pb_))))
df = [y[0] - x[0] for x, y in zip(fa, fb)]; print(f'picture times: ours minus MAME {min(df)} to {max(df)} clk; palette open while the picture is drawn: {sum(1 for x in fb if x[1] and int(x[1][1]))} pictures')
try:
    w = wave.open(M + '/mame.wav'); r = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
    t = np.fromfile(S + '/audio.s16', np.int16).reshape(-1, 3).astype(float); n = min(len(r), len(t)); q = 4800; res = []; lv = []
    for i in range(q, n - 2 * q, q):
        x = t[i:i + q]; x = x - x.mean(0)
        if x.std(0).max() < 1: continue
        z = r[i - 400:i + q + 400]; z = z - z.mean(); best = None; mx = x @ np.array([0.25/1023, .0625/255, .0625/255])
        c = np.correlate(z, mx, 'valid'); j = int(c.argmax()); y = r[i - 400 + j:i - 400 + j + q]; y = y - y.mean()
        if y.std() < 3: res.append(0); continue
        res.append(float((y * mx).sum() / np.sqrt((y ** 2).sum() * (mx ** 2).sum()))); lv.append(j - 400)
    print(f'sound: {len(res)} pieces of 0.1 s, likeness median {np.median(res):.4f}, below 0.8: {sum(x < .8 for x in res)}, delay {np.median(lv):.0f} samples; peak MAME {abs(r).max():.0f}' if res else f'sound: silent; peak MAME {abs(r).max():.0f}')
except Exception as e: print('sound:', e)
