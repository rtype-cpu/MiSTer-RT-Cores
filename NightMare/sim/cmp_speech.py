#!/usr/bin/env python3
"""Compare speech: cmp_speech.py <MAME .wav, 48 kHz> <core .s8, 8 kHz>
Both chips make one 8-bit sample every 80 clocks (8 kHz). MAME's file holds each for 6 samples."""
import sys, wave
import numpy as np

w = wave.open(sys.argv[1])
a = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0]
v = np.arange(-128, 128)
level = v * 256 + (v & 127) * 2 + (v >> 6 & 1)          # MAME's 16-bit value for each 8-bit sample
ref = v[np.abs(a[3::6, None].astype(int) - level).argmin(1)]
core = np.fromfile(sys.argv[2], np.int8).astype(int)
ref[ref == -1] = 0; core[core == -1] = 0                # the .wav file holds -1 as 0


def phrases(x, gap=400):
    nz = np.nonzero(np.abs(x) > 1)[0]
    if not len(nz): return []
    k = np.nonzero(np.diff(nz) > gap)[0]
    return list(zip(np.r_[nz[0], nz[k + 1]], np.r_[nz[k], nz[-1]] + 1))


P = [p for p in phrases(ref) if p[1] < len(core) - 400]
print(f"{len(P)} phrases in the reference, {len(phrases(core[:P[-1][1] + 400]))} in the core") if P else print("no speech")
for s, e in P:
    x = ref[s:e]; best = None
    for o in range(-400, 401):
        if s + o < 0: continue
        y = core[s + o:e + o]
        n = int((x == y).sum())
        if best is None or n > best[0]: best = (n, o, int(np.abs(x - y).max()))
    print(f"{s/8000:7.2f}s {len(x):6d} samples, {best[0]:6d} equal, largest difference {best[2]}, offset {best[1]}")
