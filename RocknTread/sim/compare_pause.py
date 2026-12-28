#!/usr/bin/env python3
"""compare_pause.py <run without pauses> <run with PAUSE> : tb_full's files, both in the game's own time. Uses what both have so far."""
import sys, struct, os
A, B = sys.argv[1:3]; rd = lambda d, n: open(os.path.join(d, n), "rb").read()
def frames(d): return {int(q[0]): q[2] for q in (l.split() for l in rd(d, "frames.txt").decode().splitlines()) if len(q) > 12}
a, b = frames(A), frames(B); k = sorted(a.keys() & b.keys()); bad = [i for i in k if a[i] != b[i]]; last = k[-1]
h = rd(B, "held.txt").decode().splitlines(); ps = [int(l.split("picture ")[1].split()[0]) for l in h if l.startswith("pause")]; ps = [p for p in ps if p < last]
same = other = 0
for l in h:
    q = l.split()
    if len(q) == 2:
        if b.get(int(q[0])) == q[1]: same += 1
        elif int(q[0]) in b: other += 1
print(f"pauses so far {len(ps)}, first in picture {ps[0] if ps else '-'}; pictures 1-{last}: {len(k) - len(bad)} the same, {len(bad)} not" + (f" (first {bad[0]})" if bad else ""))
print(f"pictures shown while paused: {same} repeat the one before, {other} do not")
D = struct.Struct("<QIHH"); N = [("sound chip", 0xa40000, 0xa40003), ("sample bank, reset", 0xa44000, 0xa4800f), ("palette", 0x300000, 0x31ffff), ("scroll", 0xb40000, 0xb4003f), ("rotation", 0xb60000, 0xb6002f), ("system controller", 0xba0000, 0xba002f), ("volume", 0xa30000, 0xa30001)]
end = last * 384 * 8 * 263 - 1000000
def bus(d): r = rd(d, "bus.bin"); return [x for x in D.iter_unpack(r[:len(r) // 16 * 16]) if x[0] < end and not x[1] >> 31]
x, y = bus(A), bus(B)
for n, lo, hi in N:
    p, q = ([r for r in z if lo <= r[1] <= hi] for z in (x, y)); m = min(len(p), len(q)); i = next((i for i in range(m) if p[i][1:] != q[i][1:]), None)
    dt = max((abs(p[j][0] - q[j][0]) for j in range(m if i is None else i)), default=0); edge = i is None and abs(len(p) - len(q)) <= 2
    print(f"{n}: {len(p)} / {len(q)} writes, " + (f"all the same in order, at most {dt} clocks apart" if edge else f"DIFFERENT from write {i if i is not None else m} on, game time {p[min(i or m, len(p) - 1)][0] / 48e6:.2f} s; before that at most {dt} clocks apart"))
r, s = rd(A, "ram.bin"), rd(B, "ram.bin"); n = min(len(r), len(s)) // 65536; o = []
for f in range(n):
    u, v = r[f << 16:f + 1 << 16], s[f << 16:f + 1 << 16]; w = [i for i in range(65536) if u[i] != v[i]]
    if w: o.append((100 * (f + 1), len(w), " ".join("%06X" % (0x100000 + i) for i in w[:12])))
print(f"memory after every 100th picture: {n - len(o)} of {n} the same" + "".join(f"\n   picture {f}: {c} bytes differ: {t}" for f, c, t in o[:12]))
r, s = rd(A, "snd.s16"), rd(B, "snd.s16"); m = min(len(r), len(s), end // 1000 * 4) // 4 * 4; r, s = (struct.unpack(f"<{m // 2}h", z[:m]) for z in (r, s)); e = [abs(p - q) for p, q in zip(r, s)]; c = sum(1 for z in e if z)
print(f"sound: {m // 4} samples, loudest {max(map(abs, r), default=0)}; {c // 2} differ" + (f", most {max(e)}, first at {next(i for i, z in enumerate(e) if z) // 2 / 48000:.3f} s" if c else ""))
