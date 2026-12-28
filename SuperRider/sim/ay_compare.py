#!/usr/bin/env python3
"""ay_compare.py <writes.log> <MAME .wav> <.s16> [<.s16> ...]: how much of the sound of MAME is there.
Edges (steps of the sound of more than 1/1000 of its swing) in the 45 ms after every envelope start with the
noise on and noise period 0, and the 20 ms steps of the whole run that sound in one and not in the other."""
import sys, wave
import numpy as np
R = 48000; w = wave.open(sys.argv[2]); m = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0]
reg = [[0] * 16, [0] * 16]; at = []; code = "--"
for l in open(sys.argv[1]):
    t = l.split()
    if t[1] == "snd" and t[2] != "00": code = t[2]
    if t[1][:2] != "ay" or t[1][3] != "_": continue
    c, r = int(t[1][2]), int(t[1][4], 16); reg[c][r] = int(t[2], 16); q = reg[c]
    if r == 13 and not q[6] & 31 and any(not q[7] >> (k + 3) & 1 and q[8 + k] & 16 for k in range(3)): at.append((float(t[0]), code))
def edges(x): return np.abs(np.diff(x.astype(float))) > np.ptp(x.astype(float)) / 1000
S = {"MAME": edges(m), **{f: edges(np.fromfile(f, np.int16)) for f in sys.argv[3:]}}
print(f"{len(at)} envelope starts with noise of period 0")
for n, e in S.items():
    k = np.array([e[int(t * R):int((t + .045) * R)].sum() for t, _ in at])
    print(f"  {n}: edges in each: median {np.median(k):.0f}, {(k < 100).sum()} with fewer than 100")
N = min(map(len, S.values())) // 960 * 960; on = {n: e[:N].reshape(-1, 960).sum(1) >= (3 if n == "MAME" else 1) for n, e in S.items()}; a = on["MAME"]
print(f"20 ms steps of the run that sound in MAME: {a.sum()} of {len(a)}")
near = lambda q: q | np.roll(q, 1) | np.roll(q, -1)
for n, b in on.items():
    if n != "MAME": print(f"  {n}: sounds only in MAME {(a & ~near(b)).sum()}, only here {(b & ~near(a)).sum()}; first only in MAME {[round(i * .02, 2) for i in np.flatnonzero(a & ~near(b))[:8]]}")
