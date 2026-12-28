#!/usr/bin/env python3
"""wav_pauses.py <core .s16> <MAME .wav> [seconds]: pauses in the recorded sound itself, side by side.
A pause: longer than [0.5] s without an edge in the sound. Edges within 1 ms with no other within 50 ms are a step of
the constant level, not a sound: MAME keeps the level of a channel that stands still, the core filters it out."""
import sys, wave
import numpy as np
LIMIT = float(sys.argv[3]) if len(sys.argv) > 3 else 0.5
def pauses(x):
    x = x.astype(float); t = np.flatnonzero(np.abs(np.diff(x)) > np.ptp(x) / 1000) / 48000
    lo, hi = np.searchsorted(t, t - 0.05), np.searchsorted(t, t + 0.05); a, b = np.searchsorted(t, t - 0.001), np.searchsorted(t, t + 0.001)
    t = np.concatenate(([0], t[(lo < a) | (hi > b)], [len(x) / 48000]))
    return [(a, b - a) for a, b in zip(t, t[1:]) if b - a > LIMIT]
a = np.fromfile(sys.argv[1], np.int16)
w = wave.open(sys.argv[2]); assert w.getframerate() == 48000
b = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0]
A, B = pauses(a), pauses(b); print(f"core {len(a)/48000:.2f} s, {len(A)} pauses; MAME {len(b)/48000:.2f} s, {len(B)} pauses, longer than {LIMIT} s")
left = list(B); worst = 0; one = []
for t, l in A:
    m = min(left, key=lambda p: abs(p[0] - t), default=None)
    if m and abs(m[0] - t) < 0.1: left.remove(m); worst = max(worst, abs(m[1] - l)); print(f"  {t:8.2f} s  core {l:6.2f} s  MAME {m[1]:6.2f} s" + ("   core longer" if l > m[1] + 0.03 else ""))
    else: one.append(f"  {t:8.2f} s  core {l:6.2f} s  no match")
print("\n".join(one + [f"  {t:8.2f} s  MAME {l:6.2f} s  no match" for t, l in left])); print(f"{len(A) - len(one)} pairs, largest difference in length {worst:.2f} s")
