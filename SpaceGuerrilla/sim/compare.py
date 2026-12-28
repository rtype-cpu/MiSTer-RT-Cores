#!/usr/bin/env python3
"""compare.py <MAME folder> <simulation folder> [json file] [flip] [upright]: one run of the core against
MAME. flip and upright: the core ran with these menu options, so the model turns its picture too.

MAME 0.276 has a fixed palette and does not turn the picture for player 2, the newer driver (March
2026) has both. So MAME's log of every write is played through the rules of the newer driver here
("model"). The model is checked against MAME 0.276 itself: its bitmap, its colour numbers and, with
the old palette, its pictures. Then the core is compared:
  events   every write to registers, palette, colours and bitmap and every palette read, in order
  memory   work RAM, bitmap, colour numbers, every so many pictures
  pictures as they left the board, against the model. The core draws line by line while the program
           writes, so the model takes for each byte the value at the time the board reads it.
           MAME notes the time of a write a few clocks before the core does it, so a byte that is
           written just when the board reads it can be seen in one of them and not yet in the other.
           pictures_equal_core_times counts with the times at which the core did the same writes."""
import glob, json, os, re, sys
import numpy as np
EV = [('t', '<u4'), ('a', '<u2'), ('d', 'u1'), ('k', 'u1')]

def f181(s, x, y):
    e = ~(x | (y if s & 1 else 0) | (~y if s & 2 else 0)); d = ~((x & ~y if s & 4 else 0) | (x & y if s & 8 else 0))
    return ~(e ^ d)

class Model:
    def __init__(m):
        m.v = bytearray(0x2000); m.c = bytearray(0x2000); m.pal = [0] * 64
        m.shift = m.ctrl = m.out = m.lat = m.pl = 0; m.modes = {}; m.on = None; m.u = 0
    def put(m, mem, o, x, t):
        mem[o] = x
        if m.on is not None and t < m.on[0][o]: (m.on[1] if mem is m.v else m.on[2])[o] = x
        if m.on is not None and m.u < m.on[0][o]: (m.on[4] if mem is m.v else m.on[5])[o] = x
    def write(m, t, a, d):
        if a >= 0xc000:
            o = a & 0x1fff; p = o + 0x100 & 0x1fff; f = m.ctrl & 15; m.modes[f] = m.modes.get(f, 0) + 1
            s = d << 8 >> m.shift; mask = 0xff00 >> m.shift; old = m.v[o] << 8 | m.v[p]
            new = old & ~mask | ~f181(f, s, old) & mask                     # the board's 74181
            if f in (0, 1, 13):                                             # MAME's rules
                want = (old & ~mask | s) if f == 0 else old | s if f == 1 else old & ~s
                assert new == want
            m.put(m.v, o, new >> 8 & 255, t); m.put(m.v, p, new & 255, t)
            if f < 2:
                if s >> 8: m.put(m.c, o, m.lat, t)
                if s & 255: m.put(m.c, p, m.lat, t)
        elif a >= 0xa000:
            if a & 0xe0: m.put(m.c, a & 0x1fff, d & 31, t)
            elif not a & 0x1c00: m.pl = d
            elif a & 0x1c00 == 0x400: m.lat = d & 31
        elif a == 0x9400: m.shift = d >> 5
        elif a == 0x9401: m.ctrl = d
        elif a == 0x9402: m.out = d
    def read(m, t, a):
        if a & 0x1ce0 == 0 and m.ctrl & 0x40:
            i = a & 31 | a >> 4 & 32; m.pal[i] = m.pl << 1 | a >> 8 & 1
            if m.on is not None: m.on[7].append((t, m.u, i, m.pal[i]))

SX, SY = np.meshgrid(np.arange(256), np.arange(32, 256))
def pens(v, c, flip):
    sx, sy = (~SX & 255, (~SY & 255) + 32 & 255) if flip else (SX, SY)
    o = (sx << 5 & 0x1f00) | sy; v = np.frombuffer(bytes(v), np.uint8); c = np.frombuffer(bytes(c), np.uint8)
    return c[o] & 31 | (v[o] >> (~sx & 7) & 1) << 5
def colours(pal):
    l = lambda n: n << 5 | n << 2 | n >> 1
    return np.array([(l(p & 7), l(p >> 6), l(p >> 3 & 7)) for p in pal], np.uint8)
def fetch_times(t, flip):
    """clock of the processor at which the board reads each byte of the picture that starts after the interrupt at t"""
    o = np.arange(0x2000); col, y = o >> 8, o & 255
    if flip: col, y = 31 - col, (~y & 255) + 32 & 255
    return (t + ((4 + y) * 320 + col * 8 - 1) / 2).tolist()

def picture(on, own, start):
    """the picture with the palette of each dot's own time: the program also loads it while the picture is drawn"""
    p = pens(on[4] if own else on[1], on[5] if own else on[2], on[3]); rgb = colours(on[6])[p]
    when = start + ((4 + SY) * 320 + SX) / 2
    for t, u, i, v in on[7]: rgb[(p == i) & (when > (u if own else t))] = colours([v])[0]
    return rgb

def load(d): return np.fromfile(d + '/events.bin', EV)
def compare(cap, sim, osd=0, upright=0):
    A, B = load(cap), load(sim); R = {'run': os.path.basename(cap.rstrip('/'))}
    fa, fb = A[A['k'] == 2], B[B['k'] == 2]; last = min(len(fa), len(fb)); R['frames'] = int(last)
    # ---- events, up to the last common interrupt
    a = A[:np.flatnonzero(A['k'] == 2)[last - 1]]; b = B[:np.flatnonzero(B['k'] == 2)[last - 1]]; a, b = a[a['k'] != 2], b[b['k'] != 2]
    n = min(len(a), len(b)); eq = (a['a'][:n] == b['a'][:n]) & (a['k'][:n] == b['k'][:n]) & ((a['d'][:n] == b['d'][:n]) | (a['k'][:n] == 1))
    bad = np.flatnonzero(~eq); same = int(bad[0]) if len(bad) else n
    R.update(events_mame=len(a), events_core=len(b), events_equal_before_first_difference=same)
    d = np.abs(a['t'][:same].astype(np.int64) - b['t'][:same].astype(np.int64)) / 2500; R['most_apart_ms'] = round(float(d.max()), 4) if same else None
    for r in range(0x9400, 0x9408):
        x, y = (z['d'][(z['k'] == 0) & (z['a'] == r)] for z in (a, b)); k = min(len(x), len(y)); R[f'writes_{r:04X}'] = [int((x[:k] == y[:k]).sum()), len(x), len(y)]
    R['unmapped'] = [int((A['k'] >= 3).sum()), int((B['k'] >= 3).sum())]
    # ---- memory and pictures
    want = {int(re.search(r'f(\d+)_ram', f)[1]) for f in glob.glob(cap + '/f*_ram.bin')} & {int(re.search(r'f(\d+)_ram', f)[1]) for f in glob.glob(sim + '/f*_ram.bin')}
    old = [int(x, 16) for x in open(cap + '/palette.txt')]
    m = Model(); k = 0; C = dict(samples=0, model_bitmap=0, model_colour=0, mame_pictures=0, model_picture=0, core_ram=0, core_bitmap=0, core_colour=0, pictures=0, pictures_equal=0, pictures_turned=0)
    worst = []; T = 0; mid = 0; C['pictures_equal_core_times'] = C['pictures_with_palette_load'] = C['core_ram_without_stack'] = C['core_ram_but_flag_bits_3_and_5_on_the_stack'] = 0
    # the same event in the core, counted from its own interrupt. A write to the bitmap comes one clock
    # later because of the shifter. A palette load is a read; RD goes low in the middle of a clock, and events.bin has whole clocks
    lead = fb['t'][:last].astype(np.int64) - fa['t'][:last].astype(np.int64); R['interrupt_core_minus_mame_clocks'] = sorted(set(lead.tolist())); lead = int(np.median(lead))
    own = A['t'].astype(float); ia = np.flatnonzero(A['k'] != 2)[:same]; ib = np.flatnonzero(B['k'] != 2)[:same]; own[ia] = B['t'][ib].astype(np.int64) - lead + np.where(B['k'][ib] == 1, -0.5, 1)
    for (t, ad, da, ki), m.u in zip(A.tolist(), own.tolist()):
        if ki == 0: m.write(t, ad, da)
        elif ki == 1: m.read(t, ad)
        elif ki == 2:
            k = ad
            if k > last: break
            if k in want:
                C['samples'] += 1; x = open(f'{cap}/f{k:05d}_ram.bin', 'rb').read(); y = open(f'{sim}/f{k:05d}_ram.bin', 'rb').read()
                C['model_bitmap'] += x[0x800:0x2800] == m.v
                # MAME 0.276 keeps the writes to the registers in A000-BFFF (A5-A7 = 0, outside of the picture) as colours
                C['model_colour'] += all(x[0x2800 + o] & 15 == m.c[o] & 15 for o in range(0x2000) if o & 0xe0)
                C['core_ram'] += x[:0x800] == y[:0x800]; C['core_ram_without_stack'] += x[:0x7c0] == y[:0x7c0]; C['core_ram_but_flag_bits_3_and_5_on_the_stack'] += x[:0x7c0] == y[:0x7c0] and all((i ^ j) & ~0x28 == 0 for i, j in zip(x[0x7c0:0x800], y[0x7c0:0x800])); C['core_bitmap'] += y[0x800:0x2800] == m.v; C['core_colour'] += y[0x2800:] == m.c
                g = f'{cap}/f{k:05d}_pix.bin'
                if os.path.exists(g):
                    q = np.frombuffer(open(g, 'rb').read(), np.uint8).reshape(224, 256, 4).astype(int); q = q[:, :, 2] << 16 | q[:, :, 1] << 8 | q[:, :, 0]
                    p = pens(m.v, x[0x2800:], False); C['mame_pictures'] += 1
                    C['model_picture'] += bool((np.array(old)[np.where(p & 32, p & 31, 0)] == q).all())
                g = f'{sim}/f{k:05d}.ppm'
                if m.on and os.path.exists(g):
                    q = np.frombuffer(open(g, 'rb').read()[-256 * 224 * 3:], np.uint8).reshape(224, 256, 3); fl = m.on[3]
                    mid += fl != (m.out >> 3 & 1 & (1 - upright)) ^ osd
                    e = int((picture(m.on, False, T) != q).any(2).sum()); C['pictures'] += 1; C['pictures_equal'] += e == 0; C['pictures_turned'] += fl; C['pictures_with_palette_load'] += bool(m.on[7])
                    if e: worst.append((k, e))
                    C['pictures_equal_core_times'] += bool((picture(m.on, True, T) == q).all())
            m.on = None; T = t
            if k + 1 in want: m.on = [None, bytearray(m.v), bytearray(m.c), None, bytearray(m.v), bytearray(m.c), list(m.pal), []]
        if m.on is not None and m.on[0] is None:
            # the program turns the picture within the first lines after the interrupt, before it begins
            i = A['t'].searchsorted(T + 5000); j = A['t'].searchsorted(T); w = A[j:i]; w = w[(w['k'] == 0) & (w['a'] == 0x9402)]
            fl = int((w['d'][-1] if len(w) else m.out) >> 3 & 1 & (1 - upright)) ^ osd; m.on[3] = fl; m.on[0] = fetch_times(T, fl)
    R.update(C); R['turned_inside_a_picture'] = mid; R['pictures_different'] = worst; R['alu_functions'] = {f'{f:X}': n for f, n in sorted(m.modes.items())}
    return R

if __name__ == '__main__':
    r = compare(sys.argv[1], sys.argv[2], int('flip' in sys.argv[3:]), int('upright' in sys.argv[3:])); r['run'] = os.path.basename(sys.argv[2])
    if len(sys.argv) > 3: json.dump(r, open(sys.argv[3], 'w'), indent=1)
    p = r['pictures_different']; r['pictures_different'] = p[:12] + (['...'] if len(p) > 12 else [])
    print('\n'.join(f'{k}: {v}' for k, v in r.items()))
