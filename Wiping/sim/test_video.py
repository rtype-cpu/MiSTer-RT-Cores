#!/usr/bin/env python3
"""Self-made picture test, no game ROMs needed.

Random screens, sprites and colours are put into the memories and the picture
of the board is compared, pixel by pixel, with a separate model written here
from the description in MAME.
"""
import os, random, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'obj', 'test'); os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, HERE)
from model import picture


def frame(path):
    d = open(path, 'rb').read(); h, body = d.split(b'\n', 1); w, ht = map(int, h.split()[1:3])
    return [[tuple(body[(y * w + x) * 3:(y * w + x) * 3 + 3]) for x in range(w)] for y in range(ht)]


def run(job):
    n, game, flip, osd = job
    r = random.Random(n); rom = bytearray(r.randbytes(0x20c00)); st = bytearray(r.randbytes(0x1404))
    if game == 2 and n % 3: st[0x400:0x800] = bytes(r.choice(range(0x40)) for _ in range(0x400)); rom[0x20300:0x20400] = bytes(0 for _ in range(256))
    if game == 2 and n % 3: rom[0x20400:0x20500] = bytes(r.choice((15, 15, 15, 3)) for _ in range(256))
    if game != 2: st[0x800:0xc00] = bytes(r.randrange(256) if r.random() < .9 else 0 for _ in range(0x400))
    if game == 0: 
        for i in range(0x81, 0x100, 2): st[0x800 + i] &= r.choice((0xfe, 0xff))
    if game == 2:
        for i in range(0x806, 0xa00, 8): st[i] &= r.choice((0, 1))
    st[0x1400] = (4 if game == 0 else 16) * flip
    p = os.path.join(OUT, f'v{n}'); open(p + '.bin', 'wb').write(rom); open(p + '.st', 'wb').write(st)
    out = subprocess.run([os.path.join(HERE, 'obj', 'tb'), p + '.bin', str(game), '3', p, 'first=2', f'flip={osd}', f'state={p}.st'],
        capture_output=True, text=True).stdout.strip()
    got = frame(p + '_00002.ppm'); want = picture(game, rom, st)
    if osd: want = [row[::-1] for row in want[::-1]]
    d = [(x, y) for y in range(224) for x in range(288) if want[y][x] != got[y][x]]
    return not d, f'{"FAIL" if d else "ok  "} game={game} board flip={flip} osd flip={osd} {len(d)} pixels differ {d[:5]} {out}'


if __name__ == '__main__':
    from multiprocessing import Pool
    jobs = [(n, n % 3, n // 3 & 1, n // 6 & 1) for n in range(36)]
    with Pool() as pool: res = pool.map(run, jobs, 1)
    for ok, line in res: print(line)
    bad = sum(not ok for ok, _ in res); print(f'{len(res) - bad} of {len(res)} passed'); sys.exit(bool(bad))
