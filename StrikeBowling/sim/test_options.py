"""Checks the pictures that test_options.sh made."""
import glob, re, numpy as np
bad = n = 0
def check(name, ok):
    global bad, n
    n += 1; bad += not ok
    if not ok: print('FAIL', name)
def load(p):
    r = {}
    for f in sorted(glob.glob(p + '_[0-9]*.ppm')):
        d = open(f, 'rb').read(); w, h = map(int, d.split(b' 255')[0].split()[1:3])
        r[int(f[-9:-4])] = np.frombuffer(d, np.uint8, offset=len(d) - w * h * 3).reshape(h, w, 3)
    return r
def sync(p): return [float(x) for x in re.findall(r'[-0-9.]+', open(p + '.txt').read())]
a, wide = load('a'), load('wide'); base = sync('a')
print('normal:', open('a.txt').read().strip())
check('pictures', len(a) == 4 and all(p.shape == (224, 240, 3) and len(np.unique(p.reshape(-1, 3), axis=0)) > 5 for p in a.values()))
for k, p in load('flip').items(): check(f'flip {k}', (p[::-1, ::-1] == a[k]).all())
for k, p in wide.items(): check(f'edges {k}', p.shape == (224, 256, 3) and (p[:, 8:248] == a[k]).all())
for k, p in load('wideflip').items(): check(f'edges and flip {k}', (p[::-1, ::-1] == wide[k]).all())
for v in (-8, -1, 1, 7):
    for d, i, step in ('h', 3, 2), ('v', 4, 1):
        name = f'{d}{v}'; s = sync(name)
        check(name + ' rates', s[:2] == base[:2])
        check(name + f' moves {s[i] - base[i]}', s[i] - base[i] == v * step)
        for k, p in load(name).items(): check(f'{name} picture {k}', (p == a[k]).all())
p = load('pause'); check('pause holds', all((p[k] == p[642]).all() for k in range(642, 650)))
la, lp = ([l.split()[1:] for l in open(f)] for f in ('a.log', 'pause.log')); m = min(len(la), len(lp))
check('pause changes nothing', la[:m] == lp[:m])
print(f'{n} checks, {bad} failed'); raise SystemExit(bad != 0)
