#!/usr/bin/env python3
"""long_run.py <trace.txt> <writes log> <sound .wav or .s16> <script>: what happened in a long run.
Coins taken, games, lives, restarts of either program, and every pause in the sound."""
import sys, wave, re
import numpy as np
trace, log, snd, script = sys.argv[1:5]
press = [int(l.split()[0]) for l in open(script) if re.match(r'\d+ coin 1', l)]
T = {}
for l in open(trace):
    f, h = l.split(); T[int(f)] = bytes.fromhex(h)
fs = sorted(T); press = [p for p in press if p < fs[-1] - 10]
taken = [p for p in press if any(T[f][1] == T[f - 1][1] + 1 for f in range(p, p + 12) if f - 1 in T and f in T)]
full = [p for p in press if T.get(p, b'\0\0')[1] >= 9]
starts = [f for f in fs[1:] if T[f][1] == T[f - 1][1] - 1]
lost = [f for f in fs[1:] if T[f][0x42] < T[f - 1][0x42]]
print(f'{len(fs)} pictures; coins pressed {len(press)}, counted {len(taken)}, not counted {[p for p in press if p not in taken]}; credits full at {full}')
print(f'games started {len(starts)} at {starts}; lives lost {len(lost)}')
score = lambda b: b[0x43:0x47].hex(); print('highest score bytes', max(score(T[f]) for f in fs))
init, ym, gap, last = 0, 0, 0, None; longest = (0, 0)
for l in open(log):
    t = l.split()
    if len(t) == 5:
        init += t[3] == 'e00a'; s = float(t[0]); 
        if t[3] == 'e00f':
            if last is not None and s - last > longest[0]: longest = (s - last, s)
            last = s
    elif len(t) == 4: ym += 1
print(f'writes of the start-up code {init} (1 = never restarted); longest time between two sprite copies {longest[0] * 1000:.2f} ms at {longest[1]:.1f} s; YM2203 writes {ym}')
if snd.endswith('.wav'):
    w = wave.open(snd); a = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float)
    a = a.reshape(-1, w.getnchannels()).mean(1); r = w.getframerate()
else: a = np.fromfile(snd, '<i2').astype(float); r = 48000
n = r // 50; k = len(a) // n; b = a[:k * n].reshape(k, n); quiet = b.std(1) < 12
i = 0; g = []
while i < k:
    j = i
    while j < k and quiet[j]: j += 1
    if j - i >= 10: g.append((round(i / 50, 2), round((j - i) / 50, 2)))
    i = j + 1
print(f'{k / 50:.1f} s of sound, pauses of 0.2 s or more: {len(g)}, together {sum(x[1] for x in g):.1f} s, longest {max(g, key=lambda x: x[1]) if g else None}')
print('pauses (start s, length s):', g)
