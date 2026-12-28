#!/usr/bin/env python3
"""A pad as rtl/controls.sv reads it, for scripts of cap.lua and tb: turns presses into port values.

presses: (second, length in seconds, button), button = right left up down gas shift coin coinb service
A coin is on for 3 pictures however long its button is held, the next one follows after 2 more at the earliest."""
HZ = 49152000 / 811008
def ports(presses, end):
    ev = [(round(t * HZ), max(1, round(n * HZ)), b) for t, n, b in presses]
    held = lambda f, b: any(a <= f < a + n for a, n, x in ev if x == b)
    pulses = {}
    for b in ('coin', 'coinb', 'service'):
        free = 0
        for a in sorted(a for a, n, x in ev if x == b): a = max(a, free); free = a + 5; pulses.setdefault(b, []).append(a)
    coin = lambda f, b: any(a <= f < a + 3 for a in pulses.get(b, ()))
    out, wheel, foot, gear, shift, old = [], 0, 0, 0, False, {}
    for f in range(1, round(end * HZ)):
        wheel = (wheel - 4 * held(f, 'right') + 4 * held(f, 'left')) & 255
        foot = min(255, foot + 20) if held(f, 'gas') else max(0, foot - 20)
        s = held(f, 'shift')
        if s and not shift: gear ^= 1
        shift = s
        if held(f, 'up'): gear = 1
        if held(f, 'down'): gear = 0
        in6 = 0x1b | coin(f, 'coin') << 7 | coin(f, 'coinb') << 6 | (not coin(f, 'service')) << 5 | gear << 2
        for k, v in (('wheel', wheel), ('accel', foot), ('in6', in6)):
            if old.get(k, {'in6': 0x3b}.get(k, 0)) != v: out.append((f, k, v))
            old[k] = v
    return out
