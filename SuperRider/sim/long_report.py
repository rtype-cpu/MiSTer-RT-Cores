#!/usr/bin/env python3
"""long_report.py <run folder> [<run folder to compare with>]: the pauses in the sound of a long run.

A pause is more than 0.5 s in which no channel of the two AY-3-8910 can be heard (volume 0, or tone and
noise off), or more than 0.5 s in a game without any write to them. Each one gets the state
of the game, the last code sent to each chip and the code that ended it. With a second run the pauses
are laid side by side: at the same moment as long as the two runs are the same, and by cause for all.
Read from writes.log and events.log (tb.cpp, cap.lua)."""
import os, re, sys
from collections import defaultdict
LIMIT = 0.5
def load(d):
    out = []
    for i, n in enumerate(("events.log", "writes.log")):
        for l in open(os.path.join(d, n)):
            t = l.split()
            if len(t) >= 4: out.append((float(t[0]), i, t[1], t[2], int(t[3])))
    out.sort(key=lambda e: e[0]); return out
def heard(r, t):      # r[16]: when the envelope has died away
    return any((r[8 + i] & 0xf or r[8 + i] & 0x10 and t < r[16]) and (~r[7] >> i & 1 or ~r[7] >> (i + 3) & 1) for i in range(3))
def pauses(d):
    ev = load(d); reg = [[0] * 16 + [0.0], [0] * 16 + [0.0]]; ram = {}; code = ["--", "--"]; env = 0; silent = []; still = []; quiet = []
    end = ev[-1][0]; s0 = (0.0, 1, {}, tuple(code)); w0 = (0.0, 1, {}, tuple(code)); last = play = 0.0; g0 = None; mark = []
    def close(lst, a, t, f, nxt):
        if t - a[0] > LIMIT:
            m = [x for x in mark if a[0] <= x[0] <= t]
            lst.append(dict(at=a[0], pic=a[1], len=t - a[0], ram=a[2], codes=a[3], next=nxt, mark=m))
    for t, _, k, v, f in ev:
        for r in reg:          # an envelope that ended since the last write
            e = r[16]
            if last <= e < t and not s0 and not heard(reg[0], e) and not heard(reg[1], e): s0 = (e, f, dict(ram), tuple(code))
        last = t
        if k == "quiet": quiet.append((t, float(v))); continue
        if k.startswith("ram_"):
            ram[k[4:]] = v
            if f <= 300: continue       # memory test
            mark.append((t, k[4:], v))
            if k[4:] == "8090":
                if v != "00" and g0 is None: g0 = t
                if v == "00" and g0 is not None: play += t - g0; g0 = None
        elif k == "snd" and v != "00": code[0 if int(v, 16) & 0x40 else 1] = v; mark.append((t, "code", v))
        elif k == "reset": reg = [[0] * 16 + [0.0], [0] * 16 + [0.0]]; s0 = s0 or (t, f, dict(ram), tuple(code))
        elif re.match("ay[01]_", k):
            c, n = int(k[2]), int(k[4], 16); reg[c][n] = int(v, 16)
            if n == 13: reg[c][16] = t + 256 * max(1, reg[c][11] | reg[c][12] << 8) / 1.536e6 if int(v, 16) & 15 in (0, 1, 2, 3, 4, 5, 6, 7, 9, 15) else 1e9
            env += n in (8, 9, 10) and int(v, 16) >> 4 & 1
            close(still, w0, t, f, mark[-1] if mark else None); w0 = (t, f, dict(ram), tuple(code))
            h = heard(reg[0], t) or heard(reg[1], t)
            if h and s0: close(silent, s0, t, f, mark[-1] if mark else None); s0 = None
            if not h and not s0: s0 = (t, f, dict(ram), tuple(code))
    if s0: close(silent, s0, end, 0, ("", "end", "of the run"))
    close(still, w0, end, 0, ("", "end", "of the run"))
    if g0 is not None: play += end - g0
    return dict(silent=silent, still=still, quiet=[q for q in quiet if q[1] > LIMIT], env=env, end=end, play=play, ev=ev)
def game(p): return p["ram"].get("8090", "00") != "00"
def ingame(p): return game(p) or any(m[1] == "8090" and m[2] != "00" for m in p["mark"])
def state(p):
    r = p["ram"]; return ("game" if game(p) else "demo") + f" step {r.get('80A0','--')} part {r.get('80A1','--')} hit {r.get('8505','--')}"
def ended(p): return next((f"code {m[2]}" for m in reversed(p["mark"]) if m[1] == "code"), "no code")
def cause(p): return (state(p), "after " + "/".join(p["codes"]), "until " + ended(p))
def line(p): return f"{p['at']:9.3f} s  picture {p['pic']:6d}  {p['len']:7.3f} s  {'  '.join(cause(p))}"
A = pauses(sys.argv[1]); B = pauses(sys.argv[2]) if len(sys.argv) > 2 else None
for n, r in (("first", A), ("second", B)):
    if not r: continue
    s, w = r["silent"], [p for p in r["still"] if ingame(p)]
    print(f"{n} run: {r['end']:.3f} s, {r['play']:.3f} s in a game; volumes set to the envelope {r['env']} times")
    print(f"  silent > {LIMIT} s: {len(s)}, in a game {sum(map(ingame, s))}, longest there {max((p['len'] for p in s if ingame(p)), default=0):.3f} s; output of the chips still > {LIMIT} s: {len(r['quiet']) if any(e[2] == 'quiet' for e in r['ev']) else 'not measured'}")
    print(f"  no write > {LIMIT} s in a game: {len(w)}, longest {max((p['len'] for p in w), default=0):.3f} s")
if not B:
    for k in ("silent", "still"):
        print(f"\n{k}:"); [print(line(p)) for p in A[k] if k == "silent" or ingame(p)]
    sys.exit()
def seq(r): return [(e[2], e[3], e[4], e[0]) for e in r["ev"] if e[2] == "snd" or e[2].startswith(("ay", "ram_"))]
for what in ("snd", "ram_", "ay"):
    x, y = ([e for e in seq(r) if e[0].startswith(what)] for r in (A, B)); m = min(len(x), len(y))
    i = next((i for i in range(m) if x[i][:2] != y[i][:2]), m)
    print(f"{what}: the first {i} of {len(x)} and {len(y)} are the same" + (f"; first other one in picture {x[i][2]} ({x[i][0]} {x[i][1]}) and {y[i][2]} ({y[i][0]} {y[i][1]})" if i < m else ""))
for k in ("silent", "still"):
    g = defaultdict(lambda: ([], []))
    for i, r in enumerate((A, B)):
        for p in r[k]:
            if k == "silent" or ingame(p): g[cause(p)][i].append(p)
    print(f"\n{k}, by cause: number and shortest-longest in the first run, in the second run")
    f = lambda l: f"{len(l):3d} {min(p['len'] for p in l):7.3f}-{max(p['len'] for p in l):7.3f}" if l else "  0         -       "
    for c, (a, b) in sorted(g.items(), key=lambda q: -max(p["len"] for p in q[1][0] + q[1][1])): print(f"  {f(a)}  {f(b)}  {'  '.join(c)}")
    print(f"{k}, longer in the first run than any of the same cause in the second (more than 1 picture):")
    for c, (a, b) in g.items():
        top = max((p["len"] for p in b), default=0)
        for p in a:
            if p["len"] > top + 0.017: print("  " + line(p) + f"  second run: {f'{top:.3f} s' if b else 'none of this cause'}")
