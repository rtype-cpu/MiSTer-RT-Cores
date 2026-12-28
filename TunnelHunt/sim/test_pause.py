"""test_pause.py run.PICTURE.WAY.vid ...: are 60 pictures in Pause the same? Pictures 0 and 1 are left out: Pause starts there."""
import sys, numpy as np
P = 239 * 512; bad = 0; W = {0: 'original', 1: 'clockwise', 2: 'counterclockwise', 4: 'original, from row 100', 5: 'clockwise, from row 100', 6: 'counterclockwise, from row 100'}
F = sorted((int(f.split('.')[-3]), int(f.split('.')[-2]), f) for f in sys.argv[1:])
for n, w, f in F:
    a = np.fromfile(f, np.uint8).reshape(-1, P); assert len(a) >= 62, (f, len(a)); d = (a[2:62] != a[2]).sum(1); c = len(np.unique(a[2])); bad += d.any()
    print(f'picture {n}, {W[w]}: {c} colours, ' + ('60 the same' if not d.any() else f'{(d > 0).sum()} of 60 differ, most {d.max()} half pixels'))
print(f'{len(F)} pauses, {len(F) - bad} stand still, {bad} do not'); sys.exit(bool(bad))
