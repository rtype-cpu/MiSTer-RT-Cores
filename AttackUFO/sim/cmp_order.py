"""Writes of a run with the board's own timing (log=1) against MAME's log: order and values.
cmp_order.py <MAME log.txt> <run .dif> <pictures>"""
import sys
P = int(sys.argv[3]); a = []; fr = 0; b = []
for l in open(sys.argv[1]):
    if l[0] == 'F': fr += 1; fc = int(l.split()[1])
    elif l[0] == 'W': x = l.split(); a.append((x[2], x[3], fr, int(x[1])))
    if fr >= P: break
for l in open(sys.argv[2]):
    if l[0] == 'W': x = l.split(); b.append((x[2], x[3], int(x[4]), int(x[1])))
b = [x for x in b if x[2] < P]
n = min(len(a), len(b)); i = 0
while i < n and a[i][:2] == b[i][:2]: i += 1
same = {};
for x, y in zip(a[:i], b[:i]): same[y[2] - x[2]] = same.get(y[2] - x[2], 0) + 1
print(f'writes: MAME {len(a)}, board timing {len(b)}; the first {i} have the same order and values')
print('of these, picture number ours minus MAME:', ', '.join(f'{k:+d}: {v}' for k, v in sorted(same.items())))
if i < n: print('first difference: MAME', a[i], 'ours', b[i])
