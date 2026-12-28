import json, sys
for f in sys.argv[2:]:
    op = f.split('/')[-1][:2]
    with open(f) as h: d = json.load(h)
    with open(f'{sys.argv[1]}/{op}.txt', 'w') as o:
        for t in d:
            r = [op]
            for k in ('initial', 'final'):
                s = t[k]; r += [s['pc'], s['s'], s['a'], s['x'], s['y'], s['p'], len(s['ram'])]
                for m in s['ram']: r += m
            r.append(len(t['cycles']))
            for c in t['cycles']: r += [c[0], c[1], int(c[2] == 'write')]
            print(*r, file=o)
