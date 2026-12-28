#!/usr/bin/env python3
"""mkrandom.py coin <key 2|1> <seconds> <presses> <seed> <out>
   mkrandom.py pause <pauses> <seed> <out>
Scripts with presses and pauses at random moments, for tb.cpp (<out>.txt) and for MAME (<out>_mame.txt).
coin: key 2 = Coin 1, 1 = Service, held for <seconds> (60.606 pictures each), 15 to 45 pictures apart. The game
looks once in a picture, in the interrupt at its start, so MAME gets each change at the next start. The credits
(8083) go back to 0 before every eighth press. pause: pauses of 1 to 90 pictures in the demo with one of 660 (over
10 s), a coin of 6 pictures before, across the start, inside, across the end or none; <out>_want.txt lists what the
game may count: 1 if the game ran during at least two looks with the coin in, 0 if in none."""
import random, sys
kind, *a = sys.argv[1:]
if kind == "coin":
    key, sec, n, seed, out = int(a[0]), float(a[1]), int(a[2]), a[3], a[4]; random.seed(seed + a[0] + a[1]); t = 320.0; core, mame = [], []
    for i in range(n):
        if i % 8 == 0: core.append((int(t) + 1, "poke8083", 0)); mame.append((int(t) + 1, "poke8083", 0)); t += 3
        t = int(t) + random.randint(0, 5) + random.uniform(0.08, 0.99); u = t + sec * 60.606
        if u % 1 < 0.08: u += 0.08
        for x, v in ((t, 3 & ~(1 if key == 2 else 2)), (u, 3)): core.append((f"{x:.4f}", "sys", v)); mame.append((int(x) + 1, "sys", v))
        t = u + random.randint(15, 45)
    print(int(t) + 20)
    open(out + "_mame.txt", "w").write("".join(f"{x} {k} {v}\n" for x, k, v in mame))
else:
    n, seed, out = int(a[0]), a[1], a[2]; random.seed(seed); t = 330.0; core = []; want = []
    for i in range(n):
        if i % 8 == 0: core.append((int(t) + 1.0, "poke8083", 0)); t += 3
        length = 660 if i == n // 2 else random.choice([random.uniform(0.1, 3), random.uniform(3, 90)]); p = int(t) + 12 + random.uniform(0.05, 0.99); q = p + length; hold = 6
        where = ["before", "start", "inside", "end", "none"][i % 5]
        if where == "inside" and length < 9: where = "none"
        c = {"before": p - 9, "start": p - 3, "inside": p + (length - hold) / 2, "end": q - 3, "none": None}[where]
        core += [(p, "pause", 1), (q, "pause", 0)]
        if c: core += [(c, "sys", 2), (c + hold, "sys", 3)]
        looks = 0 if c is None else sum(1 for k in range(int(c) + 1, int(c + hold) + 1) if not p < k <= q)
        want.append(f"{i} {where} {p:.3f} {q:.3f} {looks}\n"); t = max(q, (c or 0) + hold) + 25
    core.sort(key=lambda x: x[0]); print(int(t) + 20); core = [(int(x) if x == int(x) else f"{x:.4f}", k, v) for x, k, v in core]
    open(out + "_want.txt", "w").write("".join(want))
open(out + ".txt", "w").write("".join(f"{x} {k} {v}\n" for x, k, v in core))
