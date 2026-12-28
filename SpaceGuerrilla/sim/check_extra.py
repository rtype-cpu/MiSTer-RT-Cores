#!/usr/bin/env python3
"""check_extra.py <MAME folder> <folder of the extra runs> <results folder>: what the runs of make_results.py do not
cover. full: every one of the 40 million clocks (STEP=1). free, free2: the board's own timing, with the picture moved to
both ends; free2 is paused from picture 120 to 180. interrupts: the instruction that each
interrupt meets (NMI=1 of cap.lua, nmi=1 of tb), switches 08. sound: the loudness of the sound in a game."""
import json, sys
import numpy as np
from compare import compare, load
cap, d, out = sys.argv[1:4]; R = {}
r = compare(cap + '/play', d + '/full'); R['full_clock_rate'] = {k: r[k] for k in ('frames', 'events_mame', 'events_core', 'events_equal_before_first_difference', 'most_apart_ms', 'samples', 'core_ram', 'core_bitmap', 'core_colour', 'pictures', 'pictures_equal', 'pictures_equal_core_times')}
for n in ('free', 'free2'):
    e = load(f'{d}/{n}'); f = e[e['k'] == 2]; p = np.diff(f['t'].astype(np.int64)); R[n] = dict(pictures=len(f), clocks_per_picture=sorted(set(p.tolist())), pictures_per_second=round(2.5e6 / float(np.mean(p)), 4))
    if n == 'free2':
        w = np.histogram(np.searchsorted(f['t'], e['t'][e['k'] == 0]), np.arange(0, 302))[0]
        R['pause'] = dict(writes_in_pictures_60_to_119=int(w[60:120].sum()), writes_in_pictures_122_to_179=int(w[122:180].sum()), writes_in_pictures_181_to_240=int(w[181:241].sum()))
a, b = ([l.split() for l in open(f'{p}/nmi.txt')] for p in (cap + '/nmi_dsw08', d + '/nmi'))
R['interrupts'] = dict(mame=len(a), core=len(b), same_return_address=sum(x[:2] == y[:2] for x, y in zip(a, b)), clocks_core_minus_mame=sorted({int(y[2]) - int(x[2]) for x, y in zip(a, b)}))
x = np.fromfile(d + '/sound/sound.s16', np.int16).astype(int)
R['sound'] = dict(seconds=round(len(x) / 48077, 1), peak=int(np.abs(x).max()), samples_at_the_limit=int((np.abs(x) >= 32767).sum()), rms_before_the_game=round(float(x[:48077 * 3].std()), 1), rms_in_the_game=round(float(x[48077 * 6:].std()), 1))
json.dump(R, open(out + '/extra_checks.json', 'w'), indent=1); print(json.dumps(R, indent=1))
