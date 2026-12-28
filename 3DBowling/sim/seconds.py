#!/usr/bin/env python3
"""seconds.py <recording prefix> ... : how long the program waits before it bowls itself. Its counter 0E37/0E4B gets 10 per
rising edge of SENSE; the wait is the time from its zero to the first ball noise. The screen promises 120, 3, 4 or 5 seconds"""
import sys
for p in sys.argv[1:]:
    r = open(p + '.ram', 'rb').read(); n = len(r) // 1280; L = [l.split() for l in open(p + '.log')]
    fr = [int(x[0]) / 5e6 for x in L if x[1] == 'f']; c = [r[i * 1280 + 0x37] * 256 + r[i * 1280 + 0x4b] for i in range(n)]
    roll = [int(x[0]) / 5e6 for x in L if x[1] == 'w' and x[2] == '0c00' and x[3] in ('02', '80')]
    roll = [t for t in roll if t > 7]
    if not roll: print(p.split('/')[-2], 'recording ends before the ball'); continue
    roll = roll[0]; i = max(k for k in range(1, n) if fr[k] < roll - .5 and c[k] < c[k - 1])
    top = max(c[k] for k in range(i, n) if fr[k] <= roll)
    print('%-22s counter at 0 at %.2f s, highest %d, ball at %.2f s: %.2f s' % (p.split('/')[-2], fr[i], top, roll, roll - fr[i]))
