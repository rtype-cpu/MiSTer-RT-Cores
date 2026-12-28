#!/usr/bin/env python3
"""compare.py dir [mame_prefix tb_prefix] : pictures, RAM and port writes of a MAME run and a simulation run"""
import sys, gzip, numpy as np, os, collections
d = sys.argv[1]; m, t = sys.argv[2:4] if len(sys.argv) > 3 else ('m', 't')
strip = len(sys.argv) > 4   # any fourth word: the 32 pixels behind the upper score line may be bright in MAME and black here
class Packed:
    """pictures read one after the other, the last 64 are kept"""
    def __init__(self, f): self.f = gzip.open(f); self.n = 0; self.keep = {}
    def __len__(self): return 1 << 30
    def __getitem__(self, i):
        while self.n <= i:
            self.keep[self.n] = np.frombuffer(self.f.read(256*224*4), np.uint32).reshape(224, 256); self.keep.pop(self.n - 64, None); self.n += 1
        return self.keep[i]
def pics(p):
    idx = [int(x) for x in open(f'{d}/{p}.idx').read().split('\n')[:-1]]
    f = f'{d}/{p}.raw'   # raw, or compressed with gzip
    if os.path.exists(f): raw = np.memmap(f, np.uint32, 'r', shape=(os.path.getsize(f) // (256*224*4), 224, 256))
    else: raw = Packed(f + '.gz')
    return [i for i in idx if i < len(raw)], raw
mi, mr = pics(m); ti, tr = pics(t); L = 0x800
ma = open(f'{d}/{m}.ram', 'rb').read(); ta = open(f'{d}/{t}.ram', 'rb').read(); N = min(len(mi), len(ti), len(ta)//L, len(ma)//L)
cm, ct = {}, {}
def h(raw, i, c):
    if i not in c:
        p = raw[i] & 0xffffff
        if strip:
            for part in (p[:, :32], p[:, 224:]): part[(part == 0x0000ff) | (part == 0xff00ff)] = 0
        c[i] = hash(p.tobytes())
    return c[i]
same = near = work = tiles = 0; bad = []; cnt = []
N -= 1
for f in range(N):
    # MAME hands out the picture of the frame before
    a = h(tr, ti[f], ct); k = f + 1
    if a == h(mr, mi[k], cm): same += 1
    elif any(a == h(mr, mi[g], cm) for g in range(max(0, k-1), min(len(mi), k+2))): near += 1
    else: bad.append(f); cnt.append(int(((tr[ti[f]] ^ mr[mi[k]]) & 0xffffff != 0).sum()))
    # the stack (43a0-43ff) is left out: old return addresses depend on the moment of the interrupt
    work += ma[f*L:f*L+0x3a0] == ta[f*L:f*L+0x3a0]; tiles += ma[f*L+0x400:f*L+L] == ta[f*L+0x400:f*L+L]
def writes(p):
    o = collections.defaultdict(list); fr = 0
    for l in open(f'{d}/{p}.log', errors='replace'):
        w = l.split()
        if len(w) < 4: continue
        if w[1] == 'frame':
            fr += 1
            if fr >= N: break
        else: o[w[2]].append((w[3], int(w[0])))
    return o
A, B = writes(m), writes(t); tot = eq = 0; first = []
for k in sorted(set(A) | set(B)):
    a, b = [x[0] for x in A[k]], [x[0] for x in B[k]]; n = min(len(a), len(b)); i = next((i for i in range(n) if a[i] != b[i]), n)
    tot += max(len(a), len(b)); eq += i
    if i < max(len(a), len(b)) - 2: first.append(f'port {k} from write {i} of {len(a)}/{len(b)}')
print(f'{os.path.basename(d.rstrip("/"))}: {N} frames | same picture {same}, one frame off {near}, different {len(bad)} | work RAM same {work}, characters same {tiles} | port writes {eq}/{tot} equal in order' + (' | ' + '; '.join(first) if first else ''))
if bad:
    print('   different:', bad[:10], '...', bad[-3:], 'pixels: median %d max %d' % (np.median(cnt), max(cnt)))
