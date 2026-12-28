#!/usr/bin/env python3
"""compare_tones.py play <mame.wav> <core.s16 or .s240>: loudness second by second, seven bands, likeness of the
spectrum and loud and quiet moments apart.
compare_tones.py steps <list> <mame.wav> <core.ay12> <core.s16>: the volumes, envelope shapes and noise of ay_rom.py."""
import sys, wave
import numpy as np
r = 48000
def wav(f): w = wave.open(f); return np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
def high(x):
    n = 1 << int(np.ceil(np.log2(len(x) + r))); f = np.fft.rfftfreq(n, 1 / r); return np.fft.irfft(np.fft.rfft(x, n) * (1j * f / (1j * f + 9.1)), n)[:len(x)]
def core48(f):
    x = np.fromfile(f, np.int16).astype(float)
    if not f.endswith('.s240'): return x
    X = np.fft.rfft(x[:len(x) // 5 * 5]); n = len(x) // 5; return np.fft.irfft(X[:n // 2 + 1], n) / 5       # no more than 24 kHz, then 48 kHz
rms = lambda x, ax=None: np.sqrt((x ** 2).mean(ax))
db = lambda q: 20 * np.log10(max(q, 1e-9))
def spec(x, n): return np.abs(np.fft.rfft(x[:len(x) // n * n].reshape(-1, n) * np.hanning(n), axis=1))
if sys.argv[1] == 'play':
    a, b = high(wav(sys.argv[2])), core48(sys.argv[3]); n = min(len(a), len(b)) // r; a, b = a[r:n * r], b[r:n * r]; n -= 1   # not MAME's first second
    A, B = (rms(x.reshape(n, r), 1) for x in (a, b)); loud = A > 60; q = B[loud] / A[loud]
    print(f'{n} seconds, {loud.sum()} with sound; core / MAME {rms(B[loud]) / rms(A[loud]):.3f}; seconds within 10 %: {(abs(q - 1) < .1).sum()}, within 20 %: {(abs(q - 1) < .2).sum()}, lowest {q.min():.3f}, highest {q.max():.3f}')
    print('per second (MAME:core):', ' '.join(f'{x:.0f}:{y:.0f}' for x, y in zip(A, B)))
    f = np.fft.rfftfreq(r, 1 / r); E, F = ((spec(x, r)[loud] ** 2).sum(0) for x in (a, b))
    for lo, hi in ((30, 100), (100, 300), (300, 1000), (1000, 2000), (2000, 4000), (4000, 8000), (8000, 20000)):
        m = (f >= lo) & (f < hi); print(f'  {lo:5d}-{hi:<5d} Hz core / MAME {np.sqrt(F[m].sum() / max(E[m].sum(), 1e-9)):.3f} ({db(np.sqrt(F[m].sum() / max(E[m].sum(), 1e-9))):+.2f} dB), {100 * E[m].sum() / E.sum():.1f} % of the sound')
    N = 4800; P, Q = spec(a, N), spec(b, N); w = rms(a[:len(a) // N * N].reshape(-1, N), 1); v = rms(b[:len(b) // N * N].reshape(-1, N), 1); on = w > 60
    edge = np.unique(np.round(np.geomspace(3, N // 2 * .83, 49)).astype(int)); band = lambda S: np.sqrt(np.add.reduceat(S ** 2, edge[:-1], axis=1)); P, Q = band(P), band(Q)
    c = (P * Q).sum(1) / np.maximum(np.sqrt((P ** 2).sum(1) * (Q ** 2).sum(1)), 1e-9)
    print(f'likeness of the spectrum (tenths of a second, about {len(edge) - 1} bands, 1 = the same shape): mean {c[on].mean():.4f}, median {np.median(c[on]):.4f}, worst twentieth below {np.quantile(c[on], .05):.4f}')
    lim = np.quantile(w[on], (1 / 3, 2 / 3))
    for name, m in (('quiet third', on & (w <= lim[0])), ('middle third', on & (w > lim[0]) & (w <= lim[1])), ('loud third', on & (w > lim[1]))):
        print(f'  {name}: {m.sum()} tenths, MAME {w[m].min():.0f} to {w[m].max():.0f}, core / MAME {rms(v[m]) / rms(w[m]):.3f} ({db(rms(v[m]) / rms(w[m])):+.2f} dB)')
else:
    L = [(float(x), float(y), z) for x, y, z in (l.rstrip().split(' ', 2) for l in open(sys.argv[2]))]
    a = wav(sys.argv[3]); two = np.fromfile(sys.argv[4], np.int16).astype(float).reshape(-1, 2) * 2; core = two.sum(1); out = core48(sys.argv[5]); ah = high(a)
    k = min(len(a), len(core)); mid = lambda x, s, e, p=.2: x[int((s + (e - s) * p) * r):int((e - (e - s) * p) * r)]
    # the program's delay is a little longer than the list says (the turns of its loops): stretch by the last step seen
    zero = np.median(a[int(.5 * r):int(.9 * r)]); last = lambda x, z: np.flatnonzero(abs(x[:k] - z) > 60)[-1] / r
    want = max(e for s, e, n in L if n.startswith('noise')); ka, kb = last(a, zero) / want, last(core, 0) / want
    print(f'the last sound ends at {last(a, zero):.3f} s in MAME, {last(core, 0):.3f} s in the core')
    for chip in ('chip1', 'chip2'):
        for kind in ('level', 'tone'):
            R = []
            for s, e, n in L:
                if n.startswith(kind + ' ' + chip):
                    if kind == 'level': R.append((np.median(mid(a, s * ka, e * ka)) - zero, np.median(mid(core, s * kb, e * kb))))
                    else: R.append((rms(mid(ah, s * ka, e * ka)), rms(mid(out, s * kb, e * kb))))
            R = np.array(R); print(f'{chip} {kind}: volume: MAME / core (core / MAME)', ' '.join(f'{i}:{x:.0f}/{y:.0f}' + (f'({y / x:.2f})' if x > 20 else '') for i, (x, y) in enumerate(R)))
    for s, e, n in L:
        if n.startswith('envelope'):
            T = []
            for x, z, g in ((a, zero, ka), (core, 0, kb)):
                y = x[int(s * g * r):int(e * g * r)] - z; j = np.flatnonzero(abs(np.diff(y)) > 6); st = np.concatenate([[0], j + 1]) if len(j) else np.array([0]); ends = np.append(st[1:], len(y))
                keep = ends - st > 200; val = [round(float(np.median(y[p:q]))) for p, q in zip(st[keep], ends[keep])]
                m = [val[0]] + [q for p, q in zip(val, val[1:]) if abs(p - q) > 6]; T.append((m, len(set(round(q / 12) for q in m)), np.diff(st[keep]) / r))
            (ma, da, ta), (mb, dbb, tb) = T; med = lambda t: float(np.median(t)) if len(t) else 0
            print(f'{n}: different levels MAME {da}, core {dbb}; changes {len(ma) - 1} / {len(mb) - 1}; one step {med(ta) * 1000:.2f} / {med(tb) * 1000:.2f} ms; first levels MAME {ma[:18]} core {mb[:18]}')
        if n.startswith('noise'):
            x, y = mid(ah, s * ka, e * ka, .1), mid(out, s * kb, e * kb, .1); X, Y = (spec(q, 4800) ** 2 for q in (x, y)); f = np.fft.rfftfreq(4800, 1 / r); c = lambda S: (S.sum(0) * f).sum() / S.sum()
            print(f'{n}: loudness MAME {rms(x):.0f} core {rms(y):.0f} ({rms(y) / rms(x):.3f}); middle of the spectrum {c(X):.0f} / {c(Y):.0f} Hz')
