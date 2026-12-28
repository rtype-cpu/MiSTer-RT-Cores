#!/usr/bin/env python3
"""beam.py <tb prefix> <rom.bin> <from> <to> : pictures checked with the text as it stood when the beam passed (needs a run with wk0/wk1 around them).
A text cell line may show the state of up to one line earlier or later, a half-written cell included. Counts the pixels that fit no such state."""
import sys, re
import numpy as np
P, A, B = sys.argv[1], int(sys.argv[3]), int(sys.argv[4]); fl = "flip=1" in sys.argv
src = open('/w/core/sim/check_board.py').read().split('good = tot = 0')[0]; sys.argv = [sys.argv[0], P, sys.argv[2]]; exec(src); flip = fl
L = [l.split() for l in open(P + '.log')]; F = [int(l[0]) for l in L if l[1] == 'frame']
W_ = [(int(l[0]), int(l[2], 16) & 0xfff, int(l[3], 16)) for l in L if l[1] == 'wk' and l[2][0] == 'c' and int(l[2], 16) < 0xd000]
for i in range(A, B):
    m = np.array(ram[i - 1]); t0, t1 = F[i - 1], F[i]; ln = (t1 - t0) / 256; r = st[i - 1]; ev = [w for w in W_ if t0 < w[0] <= t1]
    got = raw[idx[i]] & 0xFFFFFF; got = got[::-1, ::-1] if flip != bool(r['c'] & 4) else got; f = flip != bool(r['c'] & 4)
    S = [(t0, m.copy())]
    for T, ad, v in ev: m = m.copy(); m[0x4000 + ad] = v; S.append((T, m))
    ok = m[0x4000:0x5000].tobytes() == ram[i][0x4000:].tobytes(); n = bad = alone = 0; memo = {}
    base = draw(ram[i - 1], r)
    old = int((base != got).sum())
    for row in range(224):
        v = 16 + (223 - row if f else row); T = t0 + (v + 16) * ln
        c = [k for k in range(len(S)) if S[k][0] <= T + ln and (k + 1 == len(S) or S[k + 1][0] >= T - ln)]; fit = np.zeros(256, bool)
        for k in c:
            if k not in memo: memo[k] = draw(S[k][1], r)
            fit |= memo[k][row] == got[row]
        bad += int((~fit).sum())
    print(f'picture {i}: {len(ev)} text writes, end state equal {ok}; {old} pixels differ from the state at its start, {bad} from the state at the beam')
