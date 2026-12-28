"""test_colours.py run.vid: the colours of the self test, as they come out of video_out, against the names in the service manual (page 10, Fig. 1, and page 11).
    sim/obj/tb rom.bin 480 run nowait=1 rgb=1 every=10 script=sim/scripts/selftest.txt      (the board's own picture, so the manual's right is up)"""
import sys, numpy as np
S = 239 * 512 * 3; a = np.fromfile(sys.argv[1], np.uint8); a = a[:a.size // S * S].reshape(-1, 239, 512, 3); bad = 0
near = lambda x, y: abs(int(x) - int(y)) <= 2
NAMES = {'LT GRAY': lambda r, g, b: near(r, g) and near(g, b) and 100 < r < 240, 'WHITE': lambda r, g, b: min(r, g, b) == 255, 'BLACK': lambda r, g, b: max(r, g, b) == 0,
    'YELLOW': lambda r, g, b: r > 100 and near(r, g) and b == 0, 'GREEN': lambda r, g, b: g > 100 and r == b == 0, 'PURPLE': lambda r, g, b: r > 100 and near(r, b) and g == 0,
    'RED': lambda r, g, b: r > 100 and g == b == 0, 'BLUE': lambda r, g, b: b > 100 and r == g == 0, 'DK BLUE': lambda r, g, b: 0 < b < 100 and r == g == 0,
    'CYAN': lambda r, g, b: near(r, g) and b > g > 100}          # pale blue: that is what the PROMs hold
def check(where, name, p):
    global bad; c = [int(x) for x in p]; ok = NAMES[name](*c); bad += not ok; print(f'{where}: {name:8} {c[0]:02X}{c[1]:02X}{c[2]:02X} {"ok" if ok else "WRONG"}')
bars = next(i for i, p in enumerate(a) if len({tuple(x) for x in p[180, 0:448:8]}) >= 7)
for n, name in enumerate(['LT GRAY', 'YELLOW', 'CYAN', 'GREEN', 'PURPLE', 'RED', 'BLUE']): check(f'bar {n + 1}', name, a[bars][150, n * 64 + 40])
col = [tuple(x) for x in a[bars][215, 0:448]]; seq = [c for i, c in enumerate(col) if i > 12 and c == col[min(i + 6, 447)] and (c != col[i - 1] or i == 13)]
sq = [c for i, c in enumerate(seq) if i == 0 or c != seq[i - 1]]
for name, c in zip(['DK BLUE', 'WHITE', 'DK BLUE', 'BLACK'], sq): check('square', name, c)
full = []
for p in a[bars:]:
    c = p[100, 100]
    if (p[20:220, 20:440] == c).all() and c.any() and (not full or tuple(c) != full[-1]): full.append(tuple(c))
for name, c in zip(['RED', 'GREEN', 'BLUE'], full): check('whole screen', name, c)
if len(sq) < 4 or len(full) < 3: bad += 1; print('missing:', len(sq), 'squares', len(full), 'screens')
print('all as in the manual' if not bad else f'{bad} WRONG'); sys.exit(bad > 0)
