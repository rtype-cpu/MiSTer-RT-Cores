#!/usr/bin/env python3
"""compare_lines.py <capture folder> <simulation prefix>: finished pictures of consecutive frames
(EVERY=1 in MAME, every=1 in the simulation), dot by dot. MAME draws a picture at once from the
memory at its end, the core line by line. A picture is
  equal     the same as MAME's of this frame,
  one apart the same as MAME's of the frame before or after,
  mixed     every dot is the one MAME shows in this frame, the one before or the one after,
  other     has dots MAME shows in none of the three; these are listed."""
import glob, os, sys, numpy as np
cap, sim = sys.argv[1:3]
blue = np.arange(256, dtype=np.uint8); blue[[0x4f, 0xa8, 0xf7]] = 0x52, 0xad, 0xff       # see test_video.py
def pack(x): x = x.astype(np.uint32); return (x[:, 0] << 16 | x[:, 1] << 8 | x[:, 2]).reshape(224, 256)
M = {}; C = {}
for f in glob.glob(cap + '/f*_pix.bin'):
    a = np.frombuffer(open(f, 'rb').read(), np.uint8).reshape(-1, 4)[:, 2::-1].copy(); a[:, 2] = blue[a[:, 2]]; M[int(os.path.basename(f)[1:6])] = pack(a)
for f in glob.glob(sim + '_*.ppm'): C[int(f[-9:-4])] = pack(np.frombuffer(open(f, 'rb').read()[-256 * 224 * 3:], np.uint8).reshape(-1, 3))
n = dict.fromkeys(['equal', 'one apart', 'mixed', 'other'], 0); bad = []; lines = 0
for k in sorted(C):
    if not all(j in M for j in (k - 1, k, k + 1)): continue
    c, near = C[k], [M[k], M[k - 1], M[k + 1]]; d = c != near[0]; lines += int((~d.any(1)).sum())
    if not d.any(): n['equal'] += 1
    elif any((c == m).all() for m in near[1:]): n['one apart'] += 1
    else:
        o = d & (c != near[1]) & (c != near[2]); n['other' if o.any() else 'mixed'] += 1
        if o.any(): bad.append((k, int(o.sum()), [int(y) for y in np.flatnonzero(o.any(1))][:6]))
t = sum(n.values())
print(f'{t} pictures: ' + ', '.join(f'{v} {k}' for k, v in n.items()) + f'; {lines} of {t * 224} lines equal')
if bad: print('dots of none of the three (frame, dots of 57,344, lines):', bad)
