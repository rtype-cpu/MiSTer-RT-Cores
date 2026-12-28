"""compare_ram.py core.ram mame.ram: finds for each core frame a MAME frame with the same RAM, near the last one"""
import sys, numpy as np
a, b = (np.fromfile(f, np.uint8).reshape(-1, 1024) for f in sys.argv[1:3])
skip = [i for i in range(0x1e0, 0x200)] + [0x9d, 0x01]      # stack, interrupt counters
k = np.ones(1024, bool); k[skip] = False; j = 0; out = []
for i in range(len(a)):
    c = [(int((a[i][k] != b[m][k]).sum()), abs(m - j - 1), m) for m in range(max(0, j - 3), min(len(b), j + 5))]
    if not c: break
    d, _, j = min(c); out.append((i, j, d))
z = np.array(out); print('frames', len(z), 'exact', int((z[:, 2] == 0).sum()), 'median bytes different', np.median(z[:, 2]), 'offset now', z[-1, 1] - z[-1, 0])
ch = [t for n, t in enumerate(out) if n == 0 or t[1] - t[0] != out[n - 1][1] - out[n - 1][0]]
print('offset changes (core, MAME, bytes different):', ch[:20], len(ch))
c = np.zeros(1024, int)
for i, j, d in out[1:]: c += (a[i] != b[j]) & k
print('bytes that differ most (address, frames):', [('%03x' % n, int(c[n])) for n in np.argsort(-c)[:14] if c[n]])
