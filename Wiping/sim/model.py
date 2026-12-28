"""A model of the picture, written from MAME's wiping.cpp, shettle.cpp and clshroad.cpp.

picture(game, rom image, state) gives rows of (r, g, b). The state is 400h
characters, 400h colours, 400h sprites, 800h background, latch, scroll low,
scroll high, bank.
"""
def weights(res, pd=470):
    g = [1 / r for r in res]; t = sum(g) + 1 / pd; return [x / t for x in g]
RG, B = weights((1000, 470, 220)), weights((470, 220))
SCALE = 255 / sum(RG)
def mix(w, v): return int(sum(x * SCALE for i, x in enumerate(w) if v >> i & 1) + .5)


def pixels(rom, base, byte, x, inv):
    """2 bit pixel x (0-3) of a byte"""
    d = rom[base + byte] ^ (255 if inv else 0)
    return (d >> (7 - x) & 1) << 1 | (d >> (3 - x) & 1)


def picture(game, rom, st):
    code, attr, spr, back = st[:0x400], st[0x400:0x800], st[0x800:0xc00], st[0xc00:0x1400]
    latch, scroll, bank = st[0x1400], st[0x1401] | (st[0x1402] & 1) << 8, st[0x1403] & 15
    prom = rom[0x20000:]; fire = game == 2; inv = game != 0
    flip = latch >> (2 if game == 0 else 4) & 1
    img = [[0] * 288 for _ in range(224)]
    def cell(tx, ty): return (ty + 2) + (tx + 30) * 32 if tx < 2 else (ty + 2) + (tx - 34) * 32 if tx >= 34 else (tx - 2) + (ty + 2) * 32
    def char(x, y):
        """colour number, over the sprites?"""
        if flip: x, y = 287 - x, 223 - y
        i = cell(x // 8, y // 8)
        p = pixels(rom, 0xa000, code[i] * 16 + y % 8 * 2 + (x % 8 >> 2), x % 4, inv and not fire)
        k = (attr[i] & 63) * 4 + p
        if fire:
            c = (prom[0x300 + k] & 15) << 4 | prom[0x400 + k] & 15; return c, c != 15
        return prom[0x300 + (k ^ 3 if game == 0 else k)] & 15, game == 0 and attr[i] >> 7
    def wide(base, n, x, y):
        b = n * 64 + (y >> 3) * 32 + (x >> 3) * 16 + (y & 7) * 2 + (x >> 2 & 1)
        return pixels(rom, base + 0x4000, b, x & 3, inv) << 2 | pixels(rom, base, b, x & 3, inv)
    for y in range(224):
        for x in range(288):
            if not fire: img[y][x] = char(x, y)[0]; continue
            bx = (466 + scroll - x if flip else x + scroll + 42) & 511; by = 238 - y if flip else y + 16
            a = (by >> 4) * 0x80 + (bx >> 4) * 2
            p = wide(0x18000, back[a], bx & 15, by & 15) or wide(0x18000, back[a + 0x40], bx & 15, by & 15)
            img[y][x] = bank * 16 + p
    for n in range(64):
        if game == 0:
            o = n * 2; sx = spr[o + 0x101] + ((spr[o + 0x81] & 1) << 8) - 40; sy = 224 - spr[o + 0x100]
            num, col, fx, fy = (spr[o] & 63) + 64 * (spr[o + 0x80] & 1), spr[o + 1] & 63, spr[o] >> 7, spr[o] >> 6 & 1
            if flip: sy = 208 - sy
        elif game == 1:
            o = n * 8; sx = spr[o + 3] + 11; sy = 224 - spr[o + 2]; col = spr[o + 1] & 63
            if not col: continue
            num, fx, fy = (spr[o] & 63 | spr[o + 4] << 6) & 127, spr[o] >> 7, spr[o] >> 6 & 1
            if flip: sy = 209 - sy
        else:
            o = n * 8; sx = spr[o + 5] + (spr[o + 6] << 8) - 37; sy = 240 - spr[o + 1]; col = spr[o + 7] & 15
            num, fx, fy = (spr[o + 3] & 63) + (spr[o + 2] << 6) & 255, 0, 0
            if flip: sy = 240 - sy
            sy -= 16
        fx ^= flip; fy ^= flip
        for j in range(16):
            for i in range(16):
                x, y = sx + i, sy + j
                if not (0 <= x < 288 and 0 <= y < 224): continue
                p = wide(0x10000, num, i ^ (15 if fx else 0), j ^ (15 if fy else 0))
                if fire:
                    if p != 15: img[y][x] = col * 16 + p
                elif game == 1:
                    if p & 3 != 3: img[y][x] = prom[0x400 + col * 4 + (p & 3)] & 15
                else:
                    c = prom[0x400 + (col * 4 + (p & 3) ^ 3)] & 15
                    if c != 15: img[y][x] = c | 16
    for y in range(224):
        for x in range(288):
            c, over = char(x, y)
            if over: img[y][x] = c
            c = img[y][x]
            if fire: img[y][x] = tuple((prom[c + 256 * k] & 15) * 17 for k in range(3))
            else: v = prom[c]; img[y][x] = (mix(RG, v & 7), mix(RG, v >> 3 & 7), mix(B, v >> 6))
    return img
