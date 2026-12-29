#!/usr/bin/env python3
"""signs.py <out folder>: what the core's game did in each switch run (from the core's memory, not MAME's)"""
import glob, gzip, os, sys, re
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)))); from text import lines
def hist(f): 
    o = []
    for x in f:
        if not o or o[-1] != x: o.append(x)
    return o
for d in sorted(glob.glob(sys.argv[1] + '/[sgh][234g]_*')):
    if not os.path.exists(d + '/result.txt'): continue
    r = gzip.open(d + '/t/ram.gz').read(); n = len(r) // 5120; R = lambda f, a: r[f * 5120 + a]
    res = open(d + '/result.txt').read(); m = re.search(r'pictures: (\d+) of (\d+) equal, (\d+) turned.*?(?:, (\d+) of the others.*?rest (\[.*?\]))?[;\n]', res); w = re.search(r'first (\d+) of (\d+) / (\d+) equal', res)
    s = [os.path.basename(d), 'pictures %s+%s of %s, changing %s, rest %s' % (m[1], m[3], m[2], m[4], m[5]), 'writes %s of %s/%s' % w.groups(), 'coins ' + re.search(r'\(NMI\): (\d+ / \d+)', res)[1]] + ['RAM ' + re.search(r'RAM: (\d+) of', res)[1], 'up ' + re.search(r'upper layer: (\d+)', res)[1], 'low ' + re.search(r'lower layer: (\d+)', res)[1]]
    if os.path.basename(d)[0] == 's':
        s += ['credits ' + '>'.join('%02x' % c for c in hist(R(f, 0x58) for f in range(60, n))),
              'step %02x%02x offsets %02x' % (R(80, 0x8a), R(80, 0x89), R(80, 0x8d)),
              'player:turned:reads ' + ' '.join('%d:%d:%s' % (p, t, '/'.join(sorted({'%02x' % R(f, 0x73) for f in range(420, n) if (R(f, 0x91), R(f, 0x98) & 1) == (p, t)}))) for p, t in sorted({(R(f, 0x91), R(f, 0x98) & 1) for f in range(420, n)}))]
    else:
        seen = {}
        for f in range(0, n, 4):
            for l in lines(r[f * 5120:f * 5120 + 5120]):
                for x in re.findall(r'BONUS QUESTION|QUESTION +\d|CORRECT ANSWER: \w|RIGHT|WRONG', re.sub(' +', ' ', l)): seen.setdefault(x[:14] if x[0] == 'C' else x, f)
        s += [' '.join('%s@%d' % x for x in seen.items())]
    print(' | '.join(s))
