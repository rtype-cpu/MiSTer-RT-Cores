#!/usr/bin/env python3
"""switches.py <name>=<mame folder>,<simulation prefix> ...: which switches each run
had and the signs in the memory dumps that the game took them, for MAME and the core."""
import glob, re, sys
COIN = ["2 coins 1 credit"] + [f"1 coin {i} credit" + "s" * (i > 1) for i in range(1, 8)]
def load(files):
    d = {}
    for f in files:
        b = open(f, "rb").read()
        if len(b) == 0x1804: d[int(re.search(r"(\d+)\.ram$", f)[1])] = b
    return d
def changes(d, a, lo=300):
    k = sorted(d); return [(j, d[j][a - 0x8000]) for i, j in zip(k, k[1:]) if j >= lo and d[j][a - 0x8000] != d[i][a - 0x8000]]
def signs(d):
    e = d[max(d)]; m = lambda a: e[a - 0x8000]; o = []
    v = m(0x8080)
    o.append(("DIP byte (8080)", f"{v:02X}"))
    o.append(("Coinage", f"{COIN[v & 7]}: 8085={m(0x8085):02X}, credits (8083) " + " ".join(f"{b:X}@{a}" for a, b in changes(d, 0x8083))))
    t = [a for a, b in changes(d, 0x8103) if b != 0x60]; s = [b - a for a, b in zip(t, t[1:])]
    # steady steps only: at the end of a ride 5 seconds are taken off at once
    c = changes(d, 0x8103); s = [b[0] - a[0] for a, b in zip(c[1:], c[2:]) if a[1] - b[1] in (1, 7)]
    o.append(("Timer", f"{(70, 80, 90, 100)[v >> 3 & 3]}%: 8086={m(0x8086):02X}, frames per step of the timer (8103) " + (" ".join(map(str, s[:3])) or "not reached")))
    b = changes(d, 0x8102); p = changes(d, 0x80C6)
    o.append(("Bonus", f"{400000 if v & 32 else 200000}: 8088={m(0x8088):02X}, bonus given (8102) " + (f"in frame {b[0][0]}, score {d[b[0][0]][0xC6]:02X}xxxx" if b else "no, score too low")))
    p = changes(d, 0x8091); l = sorted({d[k][0x1803] >> 6 for k in d if k >= 300 and d[k][0x91]})
    o.append(("Cabinet", f"{chr(84)}able" * (v >> 6 & 1) + "Upright" * (not v & 64) + f": 8087={m(0x8087):02X}, " + (f"player 2 from frame {p[0][0]}, flip bits of the latch in all turns of player 2: " + " ".join(map(str, l)) + f"" if p else "no turn of player 2")))
    h = [a for a, b in changes(d, 0x8505) if b == 2]
    o.append(("Test mode", ("No Hit" if v & 128 else "Hit") + ": hit (8505=02) " + (f"in frame {h[0]}" if h else "never") + f", score at the end {m(0x80C6):02X}{m(0x80C5):02X}{m(0x80C4):02X}, last frame {max(d)}"))
    return o
bad = 0
for a in sys.argv[1:]:
    n, p = a.split("="); mf, cp = p.split(",")
    A, B = load(glob.glob(mf + "/f*.ram")), load(glob.glob(cp + "_*.ram")); k = set(A) & set(B)
    x, y = (signs({i: q[i] for i in k}) for q in (A, B)); same = x == y; bad += not same
    print(f"== {n}: {len(k)} dumps, MAME and core " + ("the same" if same else "DIFFERENT"))
    for (t, u), (_, w) in zip(x, y): print(f"  {t:16} {u}" + ("" if u == w else f"\n  {chr(32)*16} core: {w}"))
sys.exit(bad > 0)
