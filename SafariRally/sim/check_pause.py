"""check_pause.py reference paused events: a run with pauses against the same run without.
Bus writes: address, data and CPU clock (which stands still in a pause) of every write.
Pictures: those drawn while the CPU ran, in order, against the reference; those of a
pause among each other. Sync: every edge of both runs."""
import sys
import numpy as np
T = np.dtype([('t', '<u4'), ('a', '<u2'), ('d', 'u1'), ('x', 'u1')])
P = np.dtype([('step', '<u4'), ('c0', '<u4'), ('c1', '<u4'), ('x', '<u4')])
R, Q, E = sys.argv[1:4]
a, b = [np.fromfile(p + '.wr', T) for p in (R, Q)]
n = min(len(a), len(b)); bad = np.nonzero((a['a'][:n] != b['a'][:n]) | (a['d'][:n] != b['d'][:n]))[0]
dt = b['t'][:n].astype(np.int64) - a['t'][:n].astype(np.int64)
print(f'writes: without pauses {len(a)}, with pauses {len(b)}, compared {n}, different {len(bad)}, first {bad[:1]}, CPU clock of the write: same for {int((dt == 0).sum())}, difference {dt.min()} to {dt.max()}')
ia, ib = [np.fromfile(p + '.pi', P) for p in (R, Q)]
pa, pb = [np.memmap(p + '.pic', np.uint8, 'r').reshape(-1, 208, 128) for p in (R, Q)]
full = int((ia['c1'].astype(np.int64) - ia['c0'])[5:].max())
run = ib['c1'].astype(np.int64) - ib['c0']
still = run == 0; part = (run > 0) & (run < full - 2); whole = ~still & ~part
print(f'pictures: without pauses {len(pa)}; with pauses {len(pb)}: CPU ran {int(whole.sum())}, CPU stood still {int(still.sum())}, CPU stopped or started inside the picture {int(part.sum())}')
w = np.nonzero(whole)[0]; ok = True
if not part.any():
    m = min(len(w), len(pa)); d = [i for i in range(m) if not np.array_equal(pa[i], pb[w[i]])]
    ok = not d and abs(len(w) - len(pa)) <= 0
    print(f'  running pictures in order against the run without pauses: compared {m}, equal {m - len(d)}, different {len(d)}, left over {len(w) - m} and {len(pa) - m}')
else:
    ref = {int(s): i for i, s in enumerate(ia['step'])}; eq = df = no = px = 0
    for i in w:
        j = ref.get(int(ib['step'][i]))
        if j is None: no += 1; continue
        if np.array_equal(pa[j], pb[i]): eq += 1
        else:
            df += 1; x = pa[j] ^ pb[i]; px += int((x >> 4 != 0).sum() + (x & 15 != 0).sum())
    ok = False
    print(f'  whole running pictures against the picture of the same game step: equal {eq}, different {df} ({px} pixels), no such step {no}')
# pictures of one pause: all the same
grp = same = 0; nxt = []
i = 0; S = np.nonzero(still)[0]
while i < len(S):
    j = i
    while j + 1 < len(S) and S[j + 1] == S[j] + 1 and ib['c0'][S[j + 1]] == ib['c0'][S[i]]: j += 1
    grp += 1; same += all(np.array_equal(pb[S[i]], pb[k]) for k in S[i:j + 1]); i = j + 1
print(f'  pauses with whole still pictures: {grp}, all pictures of the pause the same: {same}')
ev = [(int(x[0]), int(x[2])) for x in map(str.split, open(E))]; L = [(ev[i + 1][0] - ev[i][0]) / 44e6 for i in range(0, len(ev) - 1, 2)]
print(f'  pauses asked for: {len(L)}, {min(L) * 1000:.3f} ms to {max(L):.2f} s, together {sum(L):.2f} s')
s, u = [np.fromfile(p + '.sync', '<u8') for p in (R, Q)]; m = min(len(s), len(u))
sd = int((s[:m] != u[:m]).sum())
print(f'sync and blank edges, clock by clock against the run without pauses: compared {m}, different {sd}')
good = ok and not len(bad) and len(a) == len(b) and grp == same and not sd
print('RESULT:', 'equal' if good else 'NOT EQUAL'); sys.exit(not good)
