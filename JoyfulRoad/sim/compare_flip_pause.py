#!/usr/bin/env python3
"""play_flip: every picture the exact half turn of the same picture of play. play_pause: everything equal to play, bit for bit"""
import glob, os, sys, numpy as np
R = os.path.join(sys.argv[1], 'sim')
def pic(f):
    b = open(f, 'rb').read(); w, h = map(int, b[:20].split()[1:3]); return np.frombuffer(b[-w * h * 3:], np.uint8).reshape(h, w, 3)
def same(a, b, cut=True):
    a, b = open(a, 'rb').read(), open(b, 'rb').read(); n = min(len(a), len(b)); return n, a[:n] == b[:n], len(a), len(b)
for s in ('joyfulr', 'mnchmobl'):
    d = f'{R}/{s}/'
    if not os.path.exists(d + 'play.done'): print(s, 'play not here'); continue
    if os.path.exists(d + 'play_flip.done'):
        F = sorted(glob.glob(d + 'play_flip_[0-9]*.ppm')); n = turned = plain = lit = 0
        for f in F:
            g = d + 'play_' + f[-9:]
            if not os.path.exists(g): continue
            a, b = pic(f), pic(g)
            if a.shape != (240, 320, 3) or a.shape != b.shape: print(s, f[-9:-4], 'left out, size', a.shape, b.shape); continue
            n += 1; turned += (a == b[::-1, ::-1]).all(); plain += (a == b).all(); lit += b.any()
        print(s, f'flip: {turned} of {n} pictures the exact half turn ({len(F)} taken, {lit} not black, {plain} equal without turning)')
        for e in ('log', 's16', 'ay12'): print('  ', e, 'bytes compared %d, equal %s (%d / %d)' % same(d + 'play_flip.' + e, d + 'play.' + e))
    if os.path.exists(d + 'play_pause.done'):
        print(s, 'pause:', open(d + 'play_pause.txt').read().strip().replace('\n', ' | ')[-400:])
        for e in ('log', 's16', 'ay12'): print('  ', e, 'bytes compared %d, equal %s (%d / %d)' % same(d + 'play_pause.' + e, d + 'play.' + e))
        for e in ('ppm', 'ram', 'main'):
            r = [same(f, d + 'play_' + f.split('_')[-1]) for f in sorted(glob.glob(d + 'play_pause_[0-9]*.' + e)) if os.path.exists(d + 'play_' + f.split('_')[-1])]; print('  ', e, sum(x[1] and x[2] == x[3] for x in r), 'of', len(r), 'equal')
