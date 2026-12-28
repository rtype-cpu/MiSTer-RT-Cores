#!/usr/bin/env python3
"""Checks the sound circuit against a model of the documented behaviour.

Each run writes one value to the sound latches, records 0.25 s and compares it
sample by sample with the model below (the line counter runs freely, so its
start value is the one thing that is searched for).
"""
import math, os, struct, subprocess, sys
from test_video import Asm, HERE, OUT, GEEBEE, BOMBBEE
CLK, SAMPLE = 49152000, 1024


def run(job):
    n, game, snd, m1, m2, fast = job
    colour = game == BOMBBEE
    a = Asm()
    if colour:
        if m1 is not None: a.put(0x6010, m1); a.put(0x6020, m2)
        else: a.put(0x6002, snd)
        a.put(0x6030, 1)
        here = a.pc; a.put(0x6003, 0)
    else:
        a.put(0x6003, snd); a.put(0x7000, 1); here = a.pc
    a.w(0xc3, here)
    p = os.path.join(OUT, f's{n}'); open(p + '.bin', 'wb').write(bytes(a.b) + bytes(0x4000))
    out = subprocess.run([os.path.join(HERE, 'obj', 'tb'), p + '.bin', str(game), '15', p, 'first=99', f'fastv={fast}'],
        capture_output=True, text=True).stdout
    raw = open(p + '.s16', 'rb').read(); got = struct.unpack(f'<{len(raw) // 2}h', raw)
    lamp = int(out.split()[-1]); start = lamp - 20 * 24          # MVI + STA = 20 CPU clocks
    line = 3072 if fast else 6144
    rate = (1438 if snd & 8 else 2875) if colour else (211 if snd & 8 else 436)
    first = start // SAMPLE + 2
    def level(clk, r): return 32767 * math.exp(-(clk - start) / r / 4096)

    def model(v0, sub):
        """v0: counter at the write, sub: clocks since its last step"""
        noise, v, res, done = 0, v0, [], 0
        for i in range(first, len(got)):
            clk = (i + 1) * SAMPLE; steps = (clk - start + sub) // line
            while done < steps:
                done += 1; v = v + 1 & 127
                if v & 3 == 2: noise = (noise << 1 & 0xffff) | (1 if noise & 1 == noise >> 10 & 1 else 0)
            k = snd & 7
            g = (v >> k + 2 & 1) if k < 4 else (not v >> k - 4 & 1 and not v >> k & 1) if k < 7 else noise >> 15
            res.append((g, noise >> 15, clk))
        return res

    if m1 is None:
        best = (10 ** 9, None)
        for v0 in range(128 if snd & 7 != 7 else 4):
            for sub in range(0, line, 512):
                bad = 0
                for (g, _, clk), s in zip(model(v0, sub), got[first:]):
                    want = level(clk, rate) * bool(g) / (2 if colour else 1)
                    if abs(want - s) > 60: bad += 1
                    if bad >= best[0]: break
                best = min(best, (bad, (v0, sub)))
        total = len(got) - first
        ok = best[0] <= total // 200         # samples that fall on an edge
        return ok, f'{"ok  " if ok else "FAIL"} board={game} sound={snd:x} fast={fast}: {best[0]} of {total} samples differ'
    # music: measure the tone and its decay (the sound channel stays silent)
    seg = got[first:]; hi = [s > 40 for s in seg]
    edges = [i for i in range(1, len(hi)) if hi[i] and not hi[i - 1]]
    f = (len(edges) - 1) * 48000 / (edges[-1] - edges[0])
    # the output is low while all counter bits that are let through are 0
    bits = [b for b in range(4) if not m2 >> b & 1]; period = 2 << max(bits)
    want = 192000 / (64 - m1) / 4 / period
    r = 1438 if m2 & 16 else 4505; i = len(seg) - 400
    top = max(seg[i:i + 200]); exp = level((first + i + 100) * SAMPLE, r) / 2
    ok = abs(f / want - 1) < .02 and abs(top / exp - 1) < .02
    return ok, f'{"ok  " if ok else "FAIL"} music1={m1} music2={m2:02x}: {f:.1f} Hz (want {want:.1f}), level {top} (want {exp:.0f})'


if __name__ == '__main__':
    from multiprocessing import Pool
    jobs = [(GEEBEE, k, None, None, 0) for k in range(8)] + [(GEEBEE, 8, None, None, 0), (GEEBEE, 15, None, None, 1)]
    jobs += [(BOMBBEE, 2, None, None, 0), (BOMBBEE, 0xf, None, None, 0)]
    jobs += [(BOMBBEE, 0, m1, m2, 0) for m1, m2 in ((0, 0), (32, 0x18), (48, 0x0c), (20, 0x10))]
    jobs = [(n, *j) for n, j in enumerate(jobs)]
    if sys.argv[1:] == ['music']: jobs = jobs[-4:]
    with Pool() as pool: res = pool.map(run, jobs, 1)
    for ok, line in res: print(line)
    bad = sum(not ok for ok, _ in res)
    print(f'{len(res) - bad} of {len(res)} passed'); sys.exit(bool(bad))
