#!/usr/bin/env python3
"""the signs that the game took each switch, in MAME and in the core; made from the write logs, the main memory and the sound"""
import os, sys, wave, numpy as np
W = sys.argv[1]; F = 474 * 262 / 7.5e6; bad = wait = 0
def M(s, k): return W + f'/mame/{s}/{k}/'
def C(s, k): return W + f'/sim/{s}/{k}'
def log(f): return [(float(l[0]) / F, l[1], l[2]) for l in (x.split() for x in open(f)) if len(l) == 3]
def both(s, k, fm, fc=None):
    """fm(log, memory(frame), sound) for MAME and for the core"""
    global bad, wait
    def snd_m():
        w = wave.open(M(s, k) + 'mame.wav'); return np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
    a = fm(log(M(s, k) + 'writes.txt'), lambda f: np.fromfile(M(s, k) + f'f{f:05d}_main.bin', np.uint8), snd_m)
    if not os.path.exists(C(s, k) + '.done'): wait += 1; return f'{a} | not finished'
    b = fm(log(C(s, k) + '.log'), lambda f: np.fromfile(C(s, k) + f'_{f:05d}.main', np.uint8), lambda: np.fromfile(C(s, k) + '.s16', np.int16).astype(float))
    if a != b: bad += 1
    return f'{a} | {b}{"" if a == b else " DIFFERENT"}'
def writes(lo, hi): return lambda L, m, s: sum(lo <= t < hi for t, _, _ in L)
for s in ('joyfulr', 'mnchmobl'):
    p = 0x112 if s == 'joyfulr' else 0x134
    print(f'\n{s}\n\n| Switch | Run | Sign | MAME | Core |\n| --- | --- | --- | --- | --- |')
    inv = lambda L, m, x: 'INV on %d times' % sum(k == 'latch4' and v == '1' for _, k, v in L)
    print('| Cabinet upright | two_upright |', "turned for player 2 |", both(s, 'two_upright', inv), '|'); print('| Cabinet cocktail | two_cocktail |', 'turned for player 2 |', both(s, 'two_cocktail', inv), '|')
    for c in (0, 1): print(f'| Continue {"on" if c else "off"} | continue_{c} | progress ({0x8000 + p:04X}) before / after the second start |', both(s, f'continue_{c}', lambda L, m, x: '%02X / %02X' % (m(1890)[p], m(2100)[p])), '|')
    print('| Freeze off, on | dip_freeze | writes in frames 1700-1890 (off), 1910-2090 (on), 2110-2300 (off) |', both(s, 'dip_freeze', lambda L, m, x: ' / '.join(str(writes(a, b)(L, m, x)) for a, b in ((1700, 1890), (1910, 2090), (2110, 2300)))), '|')
    for k, n in (('dip_attract', 'on'), ('dip_demosound', 'off')): print(f'| Demo sounds {n} | {k} | seconds with sound among the first 38 |', both(s, k, lambda L, m, x: (lambda y: sum(y[i * 48000:i * 48000 + 48000].std() > 20 for i in range(1, 38)))(x())), '|')
print('\ndifferent:', bad, 'not finished:', wait)
