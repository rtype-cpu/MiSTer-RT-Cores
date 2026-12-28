# writes.py mame.log core.log : every change of the sound registers (F8-FF), ball and colour (8000-8002), in order and in time
import sys
def load(p, dedupe):
    last = {}; o = []
    for l in open(p):
        q = l.split()
        if len(q) < 4 or q[1] != 'W': continue
        a, d = int(q[2], 16), int(q[3], 16)
        if last.get(a) == d: continue
        last[a] = d; o.append((int(q[0]), a, d))
    return o
a, b = load(sys.argv[1], 1), load(sys.argv[2], 1); n = min(len(a), len(b)); end = b[-1][0] if b else 0
a = [x for x in a if x[0] <= end + 20]; n = min(len(a), len(b))
eq = 0
while eq < n and a[eq][1:] == b[eq][1:]: eq += 1
dt = [b[i][0] - a[i][0] for i in range(eq)]
print(f"{len(a)} writes in MAME, {len(b)} in the core, {eq} equal and in the same order; time difference {min(dt)} to {max(dt)} processor cycles")
