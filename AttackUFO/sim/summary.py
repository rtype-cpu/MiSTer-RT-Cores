"""Table and totals of result files of the test bench: summary.py <file.txt> ..."""
import sys, re, os
T = [0] * 14; rows = []; g = lambda p, s: [int(x) for x in re.search(p, s).groups()]
for f in sys.argv[1:]:
    s = open(f).read()
    if 'compared with MAME' not in s: continue
    p, sw = re.search(r'pictures (\d+)', s)[1], re.search(r'switches (\w+)', s)[1]
    w, r = g(r'writes total (\d+)  PIA reads total (\d+)', s)
    wb, rb, ex, cb = g(r'writes different (\d+), PIA reads different (\d+), not in MAME (\d+), changes of the cycle difference (\d+)', s)
    rs, re_, rby, rd, rx = g(r'RAM: (\d+) samples, (\d+) equal; (\d+) bytes, (\d+) different, of these (\d+)', s)
    pc, pe, pd, ce, cd = g(r'pictures: (\d+) compared, (\d+) equal, (\d+) with differing cells; cells (\d+), differing (\d+)', s)
    ro, rin, rn, cn, cu = g(r'differing (\d+): (\d+) are in .*?, (\d+) in neither \((\d+) cells, (\d+) of', s)
    v = [int(p), w, wb, r, rb, ex + cb, rs, rd, rd - rx, pc, pe, ce, cd, cu]
    assert pe + pd == pc and rin + rn == ro and pc * 506 == ce, f
    T = [x + y for x, y in zip(T, v)]; rows.append((os.path.basename(f)[:-4], sw, v))
print('| Run | Switches | Pictures | Writes | different | PIA reads | different | moved in time or missing | RAM samples | bytes different | unexplained | Pictures compared | all equal | Cells | differing | unexplained |')
print('|---|---|' + '---:|' * 14)
for n, sw, v in rows: print(f'| {n} | {sw} | ' + ' | '.join(map(str, v)) + ' |')
print(f'| **Total** | {len(rows)} runs | ' + ' | '.join(map(str, T)) + ' |')
