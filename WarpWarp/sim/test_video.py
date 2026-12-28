#!/usr/bin/env python3
"""Self-made test program, no game ROMs needed.

A small 8080 program fills the screen with random characters, sets the ball and
the latches, takes interrupts and shows what it reads from the input ports. The
frames from the simulated board are compared, pixel by pixel, with a separate
model of the picture written here.
"""
import os, random, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'obj', 'test'); os.makedirs(OUT, exist_ok=True)
GEEBEE, NAVARONE, KAITEI, SOS, BOMBBEE, WARPWARP = range(6)
NAMES = ['geebee', 'navarone', 'kaitei', 'sos', 'bombbee', 'warpwarp']


class Asm:
    def __init__(s): s.b = bytearray(0x800); s.pc = 0
    def __call__(s, *v):
        for x in v: s.b[s.pc] = x & 255; s.pc += 1
    def w(s, op, a): s(op, a, a >> 8)
    def sta(s, a): s.w(0x32, a)
    def lda(s, a): s.w(0x3a, a)
    def put(s, a, v): s(0x3e, v); s.sta(a)


def program(game, ball, latch):
    colour, warp = game >= 4, game == WARPWARP
    ram = 0x8000 if warp else 0x2000 if colour else 0x4000
    vram = 0x4000 if colour else 0x2000
    chars = 0x4800 if colour else 0x3000
    io = 0xc000 if warp else 0x6000
    reg = io if colour else 0x6000
    lat = io + 0x30 if colour else 0x7000
    a = Asm()
    a.w(0xc3, 0x100)
    a.pc = 0x38                      # interrupt: count, acknowledge
    a(0xf5); a.lda(ram + 5); a(0x3c); a.sta(ram + 5); a.sta(vram + 0x40)
    a.put(lat + 6, 0); a.put(lat + 6, 1); a(0xf1, 0xfb, 0xc9)
    a.pc = 0x100
    a.w(0x31, ram + 0x100)           # LXI SP
    a.put(ram + 5, 0)
    a.w(0x21, 0x800); a.w(0x11, vram); a.w(0x01, 0x800 if colour else 0x400)
    loop = a.pc
    a(0x7e, 0x12, 0x23, 0x13, 0x0b, 0x78, 0xb1); a.w(0xc2, loop)
    a.put(reg, ball[0]); a.put(reg + 1, ball[1])
    for i in range(8):
        if i != 6: a.put(lat + i, latch >> i & 1)
    a.put(lat + 6, 1); a(0xfb)
    main = a.pc
    a(0x76)                          # HLT
    if colour:
        for i, src in enumerate((io + 3, io + 4, io + 0x10, io + 0x20 + 6, io + 0x20 + 1)):
            a.lda(src); a.sta(vram + 0x41 + i)
        if warp: a.lda(0x2345); a.sta(vram + 0x4a)
        a.put(io + 3, 0)
    else:
        for i in range(3): a.lda(0x5000 + i); a.sta(vram + 0x41 + i)
        a(0xdb, 0x53); a.sta(vram + 0x44)      # IN 53h
        a.lda(0x5002); a.sta(vram + 0x45)
        a(0x3e, ball[1], 0xd3, 0x61)           # OUT 61h
        a.lda(vram + 0x400 + 0x100); a.sta(vram + 0x4a)   # mirror
    a.lda(chars + 0x123); a.sta(vram + 0x48)
    a.lda(vram + 0x200); a.sta(vram + 0x49)
    a.w(0xc3, main)
    return a.b


def model(game, vram, chars, ball, latch, mono=0):
    """The picture as (r,g,b) rows, written from the driver's description."""
    colour = game >= 4
    img = [[None] * 272 for _ in range(224)]
    bgw, flip = latch >> 5 & 1, latch >> 7 & 1
    W, K, G = (255,) * 3, (0,) * 3, (127,) * 3
    RG, B = [0, 35, 69, 105, 146, 181, 215, 250], [0, 73, 154, 228]
    for row0 in range(28):
        for col0 in range(34):
            row, col = row0 + 2, col0 - 1
            idx = row + ((col & 1) << 5) if col & 0x20 else col + (row << 5)
            code = vram[idx]
            if colour:
                c = vram[idx + 0x400]; pens = (K, (RG[c & 7], RG[c >> 3 & 7], B[c >> 6]))
            elif game == NAVARONE: pens = [(K, W), (W, K)][bgw]
            elif game == SOS: pens = [(W, K), (K, W)][bgw]
            elif game == KAITEI:
                f = W if mono else (0, 255, 0) if code & 0x80 else (0, 255, 255)
                pens = (f, K) if bgw else (K, f)
            else:
                f = G if code & 0x80 else W; pens = (f, K) if bgw else (K, f)
            for yy in range(8):
                bits = chars[code * 8 + yy]
                for xx in range(8):
                    x, y = col0 * 8 + xx, row0 * 8 + yy
                    if flip: x, y = 271 - x, 223 - y
                    img[y][x] = pens[bits >> (7 - xx) & 1]
    sx, sy = {KAITEI: (1, 16), SOS: (4, 2)}.get(game, (4, 4))
    pen = (255, 0, 0) if game == KAITEI and not mono else W
    for i in range(1, sy + 1):
        for j in range(1, sx + 1):
            x, y = 264 - ball[0] - j, 240 - ball[1] - i
            if 0 <= x < 272 and 0 <= y < 224: img[y][x] = pen
    return img


def frame(path):
    d = open(path, 'rb').read()
    h, body = d.split(b'\n', 1); w, ht = map(int, h.split()[1:3])
    return [[tuple(body[(y * w + x) * 3:(y * w + x) * 3 + 3]) for x in range(w)] for y in range(ht)]


def run(job):
    n, game, seed, osd = job
    r = random.Random(seed); colour = game >= 4
    ball = (r.randrange(256), r.randrange(256)); latch = r.randrange(256) | 0x40; mono = r.randrange(2)
    chars = bytearray(r.randbytes(0x800))
    if game == GEEBEE: chars[0x400:] = chars[:0x400]
    data = bytearray(r.randbytes(0x800)); extra = r.randbytes(0x3000)
    rom = bytes(program(game, ball, latch)) + bytes(data) + extra + bytes(chars)
    p = os.path.join(OUT, f'{n}_{NAMES[game]}'); open(p + '.bin', 'wb').write(rom)
    sw0, sw1, dsw, vol = (r.randrange(256) for _ in range(4))
    out = subprocess.run([os.path.join(HERE, 'obj', 'tb'), p + '.bin', str(game), '9', p, 'first=7', 'nolock=1', f'sw0={sw0}',
        f'sw1={sw1}', f'dsw={dsw}', f'vol={vol}', f'flip={osd}', f'mono={mono}'], capture_output=True, text=True).stdout
    v = bytearray(data)
    if not colour: v = v[:0x400]
    if colour:
        v[0x41:0x46] = bytes([sw0 >> 3 & 1, sw0 >> 4 & 1, vol, dsw >> 6 & 1, dsw >> 1 & 1])
        if game == WARPWARP: v[0x4a] = rom[0x2345]
    else:
        v[0x41:0x46] = bytes([sw0, sw1, dsw, vol, dsw]); v[0x4a] = v[0x100]
    v[0x48] = chars[0x123]; v[0x49] = v[0x200]
    counts, bad = [], ''
    for f in (7, 8):
        got = frame(f'{p}_{f:05d}.ppm')
        if osd: got = [row[::-1] for row in got[::-1]]
        for c in range(1, 12):
            v[0x40] = c; want = model(game, v, chars, ball, latch, mono)
            if want == got: counts.append(c); break
        else:
            v[0x40] = 1; want = model(game, v, chars, ball, latch, mono)
            d = [(x, y) for y in range(224) for x in range(272) if want[y][x] != got[y][x]]
            bad = f'{len(d)} pixels differ, first {d[:4]}'; break
    ok = not bad and len(counts) == 2 and counts[1] == counts[0] + 1
    return ok, f'{"ok  " if ok else "FAIL"} {NAMES[game]:9} osd_flip={osd} latch={latch:02x} ball={ball} irqs={counts} {bad} {out.strip()}'


if __name__ == '__main__':
    from multiprocessing import Pool
    jobs, n = [], 0
    for g in range(6):
        for k in range(4): jobs.append((n, g, 100 + n, k & 1)); n += 1
    with Pool() as pool: res = pool.map(run, jobs, 1)
    for ok, line in res: print(line)
    bad = sum(not ok for ok, _ in res)
    print(f'{len(res) - bad} of {len(res)} passed'); sys.exit(bool(bad))
