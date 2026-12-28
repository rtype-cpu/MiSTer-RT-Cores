#!/usr/bin/env python3
"""new_mame.py <capture folder> ...: the picture circuit fed with memory from MAME, against the drawing
rules of MAME's source of December 2026 (order of the sprites, score panel in front), written out here from
its carjmbre.cpp. The same code with the older rules must give the pictures of the MAME that made the captures."""
import glob, os, subprocess, sys, tempfile
from concurrent.futures import ProcessPoolExecutor
import numpy as np, lib
rom = open(lib.IMG, 'rb').read()[0x9000:]
bits = lambda i: np.unpackbits(np.frombuffer(rom[i * 0x1000:(i + 1) * 0x1000], np.uint8).reshape(-1, 1), axis=1).astype(int)
chars = (bits(0) + 2 * bits(1)).reshape(512, 8, 8)
o = [bits(i).reshape(256, 16, 8) for i in range(2, 6)]
objs = np.concatenate(o[:2], 2) + 2 * np.concatenate(o[2:], 2)
colours = np.array(lib.core_colours(), np.uint8)
def draw(m, new):
    flip = m[0x902] & 1
    tiles = np.zeros((256, 256), int); top = np.zeros((256, 256), bool)
    for i in range(1024):
        attr = m[0x400 + i]; code = m[i] | (attr << 1 & 0x100); t = chars[code]; y, x = i // 32 * 8, i % 32 * 8
        tiles[y:y + 8, x:x + 8] = np.where(t > 0, (attr & 15) * 4 + t, -1); top[y:y + 8, x:x + 8] = (code >> 6 & 3) == 0
    if flip: tiles, top = tiles[::-1, ::-1], top[::-1, ::-1]
    im = np.where(tiles >= 0, tiles, (~m[0x900] & 1) | (~m[0x901] & 1) << 1)
    for n in [(i - 1) % 24 for i in range(23, -1, -1)] if new else range(31, -1, -1):
        sy, code, attr, sx = m[0x800 + n * 4:0x804 + n * 4]; fx, fy = attr >> 6 & 1, attr >> 7 & 1
        if flip: sy, sx, fx, fy = sy + 1, 233 - sx, 1 - fx, 1 - fy
        else: sy, sx = 241 - sy, sx - 7
        s = objs[code][::-1 if fy else 1, ::-1 if fx else 1]
        y0, y1, x0, x1 = max(sy, 0), min(sy + 16, 256), max(sx, 0), min(sx + 16, 256)
        if y0 >= y1 or x0 >= x1: continue
        s = s[y0 - sy:y1 - sy, x0 - sx:x1 - sx]; w = im[y0:y1, x0:x1]; w[s > 0] = (attr & 15) * 4 + s[s > 0]
    if new: im = np.where(top & (tiles >= 0), tiles, im)
    return colours[im[16:240]]
def one(f):
    m = np.frombuffer(open(f, 'rb').read(), np.uint8).astype(int); new, old = draw(m, 1), draw(m, 0)
    ok_old = (old == lib.mame(f.replace('_ram', '_pix'), lib.table(os.path.dirname(f)))).all()
    r = []
    with tempfile.TemporaryDirectory() as d:
        for turn in 0, 1:
            subprocess.run([lib.here + '/obj/tb', lib.IMG, '3', d + '/x', 'state=' + f, 'first=2', f'flip={turn}'], check=True, stdout=subprocess.DEVNULL)
            g = lib.ppm(d + '/x_00002.ppm'); r.append(bool(((g[::-1, ::-1] if turn else g) == new).all()))
    return f, ok_old, r[0], r[1], bool((new != old).any()), int(m[0x902] & 1)
if __name__ == '__main__':
    F = [f for c in sys.argv[1:] for f in sorted(glob.glob(c + '/f*_ram.bin'))]
    with ProcessPoolExecutor(os.cpu_count()) as p: R = list(p.map(one, F, chunksize=4))
    for r in R:
        if not all(r[1:4]): print('different:', r)
    n = len(R); print(f'{n} memories ({sum(r[5] for r in R)} with the board\'s flip): older rules = MAME\'s picture {sum(r[1] for r in R)}, core = newest rules '
        f'{sum(r[2] for r in R)}, with Flip Screen {sum(r[3] for r in R)}; newest rules change the picture in {sum(r[4] for r in R)}')
