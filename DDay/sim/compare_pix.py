#!/usr/bin/env python3
"""compare_pix.py <capture folder> <simulation prefix> <image>: the running core's pictures
against MAME's own pictures of the same moment. MAME draws one more solid column at each
end (see README), so differences there are counted apart. Also checks model.py against MAME."""
import glob, os, re, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from model import Model
cap, sim, img = sys.argv[1:4]; M = Model(open(img, 'rb').read()); n = full = rest = mod = 0; late = []
for f in sorted(glob.glob(cap + '/f*_pix.bin')):
    k = int(re.search(r'f(\d+)_pix', f)[1]); p = [f'{sim}_{j:05d}.ppm' for j in (k, k - 1, k + 1)]
    if not os.path.exists(p[0]): continue
    a = np.fromfile(f, np.uint8).reshape(224, 256, 4)[:, :, 2::-1]
    mod += (M.draw(open(f.replace('_pix', '_ram'), 'rb').read(), 'mame') == a).all()
    d = (np.frombuffer(open(p[0], 'rb').read()[-224 * 256 * 3:], np.uint8).reshape(224, 256, 3) != a).any(2)
    n += 1; full += not d.any(); c = d.copy(); c[:, [16, 239]] = False; rest += not c.any()
    if c.any(): late.append(f'{k}:{int(c.sum())}')
print(f'{n} pictures of the running core against MAME: {rest} equal without the two columns, {full} with them; model equals MAME in {mod}', *late)
