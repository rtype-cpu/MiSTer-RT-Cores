"""cmp_writes.py board.log trace.txt: compares the program's writes to the drawing circuit, colours, scroll and sound with
MAME's, for each place in the program by itself, because interrupts fall at slightly different moments"""
import sys
from collections import defaultdict
def load(f, mame):
    r = defaultdict(list)
    for l in open(f):
        w = l.split()
        if mame:
            if w[0] != 'W': continue
            a, d, p = (int(x, 16) for x in w[1:])
        else: a, d, p = (int(x, 16) for x in w[1:])
        if a < 0x1000 or 0xff80 <= a < 0xffe0: r[p].append((a, d))
    return r
A, B = load(sys.argv[1], 0), load(sys.argv[2], 1)
# the board's log has the place of the last ROM read, which can be one past the instruction
for p in sorted(A):
    if p not in B and p - 1 in B: A[p - 1] += A.pop(p)
good = bad = 0
for p in sorted(A.keys() | B.keys()):
    x, y = A[p], B[p]; n = min(len(x), len(y))
    i = next((i for i in range(n) if x[i] != y[i]), n)
    if i == n and n: good += 1; continue
    if not x: continue
    bad += 1
    print(f'{p:04x}: {len(x)} / {len(y)} writes, first {i} equal', ' '.join('%04x=%02x|%04x=%02x' % (x[j] + y[j]) for j in range(i, min(n, i + 5))))
print(good, 'places equal,', bad, 'not')
