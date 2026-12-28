"""check_sync.py run.sync [events]: every pulse and every period of HSync and VSync.
In 44 MHz clocks: line 2816, HSync 256, picture 720896, VSync 22528."""
import sys
from collections import Counter
import numpy as np
LINE, HW, PIC, VW = 2816, 256, 720896, 22528
r = np.fromfile(sys.argv[1], '<u8')
t = (r >> np.uint64(3)).astype(np.int64); s = (r >> np.uint64(1)).astype(np.int64) & 3; lv = r.astype(np.int64) & 1


def pulses(k):
    m = s == k; tt, l = t[m], lv[m]; i = 0 if l[0] else 1
    assert (l[i::2] == 1).all() and (l[i + 1::2] == 0).all()
    up, dn = tt[i::2], tt[i + 1::2]; n = min(len(up), len(dn))
    return up[:n], dn[:n]


hu, hd = pulses(0); vu, vd = pulses(1); bu, bd = pulses(2); wu, wd = pulses(3)


def show(name, x, normal):
    c = Counter((x - normal).tolist()); off = {k: v for k, v in sorted(c.items()) if k}
    print(f'  {name}: {len(x)} measured, {c[0]} normal ({normal} clocks), {len(x) - c[0]} other', 'from %+d to %+d clocks' % (min(off), max(off)) if off else '')
    return off


print(sys.argv[1], 'seconds', round(float(t[-1] - t[0]) / 44e6, 2))
a = show('HSync width', hd - hu, HW); b = show('HSync period', np.diff(hu), LINE)
c = show('VSync width', vd - vu, VW); d = show('VSync period', np.diff(vu), PIC)
e = show('HBlank period', np.diff(bu), LINE); g = show('VBlank period', np.diff(wu), PIC)
q = np.histogram(hu, bd)[0]; w = np.histogram(vu, wd)[0]
print(f'  lines {len(q)}: {int((q == 0).sum())} without HSync, {int((q > 1).sum())} with more than one; pictures {len(w)}: {int((w == 0).sum())} without VSync, {int((w > 1).sum())} with more than one')
print(f'  VSync edges that are not at the start of an HSync: {int((~np.isin(vu, hu)).sum() + (~np.isin(vd, hu)).sum())}')
for n, x in (('HSync', b), ('VSync', d)):
    if x: print(f'  {n} period, difference in clocks: times ', x if len(x) < 14 else '%d different values' % len(x))
odd = hu[:-1][np.diff(hu) != LINE]
if len(odd):
    i = np.maximum(np.searchsorted(wu, odd, 'right') - 1, 0); ln = (odd - wu[i]) // LINE
    print('  place of the lines with another period (from the HSync in that line to the next; the picture is lines 0-207):', dict(Counter('line %d' % x if x in (206, 207, 208) else 'in the picture' if x < 206 else 'in the blank lines' for x in ((ln + 208) % 256).tolist())))
wrongpos = 0
if len(sys.argv) > 2:
    # the position after each change that had 17 pictures to settle
    ev = [(int(x[0]), x[1], int(x[2])) for x in map(str.split, open(sys.argv[2])) if x[1] != 'pause']
    cur = {'hadj': 0, 'vadj': 0}; ok = 0
    for j, (at, k, v) in enumerate(ev):
        cur[k] = v; end = ev[j + 1][0] if j + 1 < len(ev) else int(t[-1])
        if end - at < 17 * PIC: continue
        x = hu[np.searchsorted(hu, end) - 2]; y = vu[np.searchsorted(vu, end) - 1]
        h = (x - bu[np.searchsorted(bu, x, 'right') - 1]) // 8; vv = (y - wu[np.searchsorted(wu, y, 'right') - 1]) // LINE
        good = h == 36 - 2 * cur['hadj'] and vv == 20 - cur['vadj']; ok += good; wrongpos += not good
    print(f'  position reached, checked before the next change: {ok} right, {wrongpos} wrong')
fail = bool(a or c or e or g or (q != 1).any() or (w != 1).any() or wrongpos)
print('  RESULT:', 'WRONG PULSES' if fail else 'one normal pulse for every line and every picture')
sys.exit(fail)
