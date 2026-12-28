#!/usr/bin/env python3
"""silence.py <name=folder of mame.sh | name=prefix of tb> ...: pauses of the sound in long
runs, and the longest time without a note (YM2151 register 08) or any write to the chip.
A pause is 50 ms or more in which the signal moves by less than 1/1000 of full scale."""
import sys, os, wave, gzip, numpy as np
def load(p):
    if os.path.isdir(p):
        w = wave.open(p + '/mame.wav'); a = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0]
        return a, w.getframerate(), open(p + '/writes.log')
    log = p + '.log'
    return np.fromfile(p + '.s16', '<i2'), 46875, open(log) if os.path.exists(log) else gzip.open(log + '.gz', 'rt')
def gaps(t, end):
    t = np.array([0.0] + t + [end]); d = np.diff(t); i = np.argsort(-d)[:3]
    return ', '.join(f'{d[k]:.2f} s at {t[k]:.0f}' for k in i)
for arg in sys.argv[1:]:
    name, p = arg.split('=', 1); a, rate, log = load(p); step = rate // 100
    b = a[:len(a) // step * step].reshape(-1, step); quiet = b.max(1).astype(int) - b.min(1) < 33
    e = np.flatnonzero(np.diff(np.r_[0, quiet.astype(int), 0])); s, l = e[::2], (e[1::2] - e[::2]) / 100
    s, l = s[l >= .05] / 100, l[l >= .05]
    later = s > 2; print(f'{name}: {len(a) / rate:.1f} s, first sound at {l[0] if len(s) and s[0] == 0 else 0:.2f} s')
    print(f'  after that {later.sum()} pauses, {l[later].sum():.1f} s in all; over 0.5 s: {(l[later] > .5).sum()}, over 1 s: {(l[later] > 1).sum()}, over 2 s: {(l[later] > 2).sum()}')
    print('  longest: ' + ', '.join(f'{l[k]:.2f} s at {s[k]:.0f}' for k in sorted(np.flatnonzero(later), key=lambda k: -l[k])[:8]))
    notes, writes = [], []
    for line in log:
        x = line.split()
        if x[1].startswith('ym_'):
            writes.append(float(x[0]))
            if x[1] == 'ym_08' and int(x[2], 16) & 0x78: notes.append(writes[-1])
    end = len(a) / rate; print(f'  notes {len(notes)}, longest without one: {gaps(notes, end)}\n  writes {len(writes)}, longest without one: {gaps(writes, end)}')
