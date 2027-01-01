#!/usr/bin/env python3
"""Checks the sound circuit against a model made from the schematics.

Each run writes one value to the sound latches, records a quarter of a second
and compares it with the model below, which works with volts, ohms and farads.
"""
import math, os, struct, subprocess, sys
from test_video import Asm, HERE, OUT, GEEBEE, BOMBBEE
SAMPLE, STEP = 1024, 256                     # clocks for one sample, for one step of the model
BEFORE = 0x4800 + 200                        # clocks of the test bench before it starts to count
CLK = 49152000


def run(job):
    n, game, snd, m1, m2 = job
    colour, a = game == BOMBBEE, Asm()
    if colour:
        if m1 is not None: a.put(0x6010, m1); a.put(0x6020, m2)
        else: a.put(0x6002, snd)
        a.put(0x6030, 1)
        here = a.pc; a.put(0x6003, 0)        # watchdog
    else:
        a.put(0x6003, snd); a.put(0x7000, 1); here = a.pc
    a.w(0xc3, here)
    p = os.path.join(OUT, f's{n}'); open(p + '.bin', 'wb').write(bytes(a.b) + bytes(0x4000))
    out = subprocess.run([os.path.join(HERE, 'obj', 'tb'), p + '.bin', str(game), '15', p, 'first=99'],
        capture_output=True, text=True).stdout
    raw = open(p + '.s16', 'rb').read(); got = struct.unpack(f'<{len(raw) // 2}h', raw)
    start = int(out.split()[-1]) - 20 * 24   # MVI + STA = 20 CPU clocks
    dt = STEP / CLK

    def line(clk):                           # the board's line counter
        x = (clk + BEFORE) // 8
        return ((x + 80) // 384 + 16) % 264  # it steps at pixel 304

    volt, drop = 1.0, 0.5 / 3.2 if colour else 0
    noise, old, y, want, clk = 0, line(start), 0.0, [], start
    k = snd & 7; worst = 0
    music = m1 is not None
    cap = 10e-6 if music else 1e-6
    first = (start // SAMPLE + 1) * SAMPLE
    notes = []
    while len(want) < len(got) - start // SAMPLE - 1:
        clk += STEP; v = line(clk)
        if v & 2 and not old & 2: noise = (noise << 1 & 0xffff) | (1 ^ noise & 1 ^ noise >> 14 & 1)
        old = v
        if music:
            # the note counter's start is not known: the mean of its 16 states
            on = sum(bin(c & ~m2 & 15).count('1') for c in range(16)) / 64
            load = on / 57e3 + 1 / 47e3 + (1 / 22e3 if m2 & 16 else 0)
        else:
            i, j = v >> k - 4 & 1 if k > 3 else 0, v >> k & 1 if k > 3 else 0
            sel = (v >> k + 2 & 1) if k < 4 else noise >> 15 if k == 7 else (i & j) if colour else 1 - (i | j)
            on = 1 - sel; load = on / 110e3 + (1 / 22e3 if snd & 8 else 0)
        if clk - start > 0.011 * CLK: volt *= 1 - dt * load / cap
        x = (2 if colour else 1) * max(volt - drop, 0) * ((206 if music else 97) / 256 if colour else 9 / 16)
        y += (min(x * on, 1) - y) * (.25 if colour else .5)
        if clk // SAMPLE != (clk - STEP) // SAMPLE: want.append(y * 32767); notes.append(x * 32767)
    seg = got[start // SAMPLE:]
    seg = seg[:len(want)]
    if not music:
        # a sample may lie anywhere between its neighbours in the model
        bad = sum(not min(want[i - 1:i + 2]) - 300 < seg[i] < max(want[i - 1:i + 2]) + 300 for i in range(4, len(seg) - 2))
        big = max(seg)
        ok = bad <= len(seg) // 100 and big > 5000
        return ok, f'{"ok  " if ok else "FAIL"} board={game} sound={snd:x}: {bad} of {len(seg)} samples differ, highest {big}'
    seg, notes = seg[:6000], notes[:6000]    # later the diode leaves little
    part = seg[200:]; bits = [b for b in range(4) if not m2 >> b & 1]
    period = 2 << max(bits); rate = 192000 / (64 - m1) / 4 / period
    hi = [s > max(part) * (2 ** len(bits) - 1) / 2 ** len(bits) * .49 * (.9999 ** i) for i, s in enumerate(part)]
    size = round(48000 / rate)
    end = seg[-size - 40:]; top = max(end); levels = len({round(s * len(bits) / top) for s in end}) if top else 0
    exp = notes[-size // 2] * len(bits) / 4
    mean = sum(seg[-size * 2:]) / (size * 2); mwant = notes[-size] * sum(bin(c & ~m2 & 15).count('1') for c in range(16)) / 64
    # the same again one note later, and not half a note later
    d = lambda s: sum(abs(a - b) for a, b in zip(seg[2000:2000 + 4 * size], seg[2000 + s:]))
    ok = abs(top / exp - 1) < .04 and abs(mean / mwant - 1) < .04 and d(size) * 3 < d(size // 2)
    return ok, f'{"ok  " if ok else "FAIL"} music1={m1} music2={m2:02x}: {rate:.1f} Hz, top {top} (want {exp:.0f}), mean {mean:.0f} (want {mwant:.0f}), {levels} levels'


if __name__ == '__main__':
    from multiprocessing import Pool
    jobs = [(GEEBEE, k, None, None) for k in range(8)] + [(GEEBEE, 8, None, None), (GEEBEE, 15, None, None)]
    jobs += [(BOMBBEE, k, None, None) for k in (2, 5, 7, 15)]
    jobs += [(BOMBBEE, 0, m1, m2) for m1, m2 in ((20, 0), (32, 0x18), (48, 0x0c), (20, 0x10))]
    jobs = [(n, *j) for n, j in enumerate(jobs)]
    if sys.argv[1:] == ['music']: jobs = jobs[-4:]
    with Pool() as pool: res = pool.map(run, jobs, 1)
    for ok, line in res: print(line)
    bad = sum(not ok for ok, _ in res)
    print(f'{len(res) - bad} of {len(res)} passed'); sys.exit(bool(bad))
