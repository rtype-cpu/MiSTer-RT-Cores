#!/usr/bin/env python3
"""Prints the constants of rtl/sound.sv from the resistor and capacitor values."""
FS = 49152000 / 256
V = lambda v: round(v * 2**22)              # volts
S = lambda vps: round(vps / FS * 2**22)     # volts per second -> per step
K = lambda tau: round((1 - 2.718281828459045 ** (-1 / (tau * FS))) * 2**24)   # RC curve
G = lambda x: round(x / FS * 2**24)         # volts per second per volt
par = lambda *r: 1 / sum(1 / x for x in r)
VP, D = 12.0, 0.5                           # supply, input of an LM3900
HI = VP - D

print('noise clock', round(7515 / FS * 2**24))
print('--- ramps: 1M, 470k or 10k, 0.1 uF; levels 100k, 120k, 1M')
print('levels', V((HI/1e6 - D/120e3)*100e3 + D), V((HI/1e6 + (HI-D)/120e3)*100e3 + D))
for n, r2 in (('ufo hit', 470e3), ('invader hit', 10e3)):
    print(n, 'down', S(HI/1e6/0.1e-6), 'up', S(((HI-D)/r2 - HI/1e6)/0.1e-6))
print('--- swept oscillators: 1M, 470k; levels 680k, 1M, 1M')
print('levels', V((HI/1e6 - (HI-D)/1e6)*680e3 + D), V((HI/1e6 + D/1e6)*680e3 + D))
for n, c in (('ufo hit', 470e-12), ('invader hit', 330e-12)):
    print(n, 'down', G(1e-6/c), 'up', G((1/470e3 - 1e-6)/c))
print('--- triggers: 4.7M, 100k, 1M, 1M, 2.2M, 470 pF')
print('release level', V((HI/2.2e6 - HI/4.7e6)*1e6 + D), 'top', V((HI-D)*0.5 + D), 'diode', V(0.6))
for n, c in (('missile', 1e-6), ('explosion', 2.2e-6), ('invader hit', 0.1e-6)):
    print(n, 'charge', K(par(1e6, 1e6)*c), 'discharge', K(1e6*c))
print('--- envelopes')
for n, r2, r3, c, hi in (('invader hit', 10e3, 1e6, 0.47e-6, HI), ('missile', 10e3, 1.5e6, 0.22e-6, HI), ('ufo hit', 100e3, 1e6, 1e-6, VP)):
    print(n, 'up', S(((hi-D)/r2 - HI/r3)/c), 'down', S(HI/r3/c))
print('missile gate charge', K(par(1e3, 560e3)*0.1e-6), 'to', V((HI-0.6-D)*560/561 + D), 'discharge', K(560e3*0.1e-6))
print('explosion charge', K(par(10e3, 680e3)*1e-6), 'to', V((HI-0.6-D)*680/690 + D), 'discharge', K(680e3*1e-6))
print('--- missile oscillator: 1M, 560k, 2.2M, 1M, 4.7M, 3.3M, 330 pF')
R1 = par(1e6, 330e3) + 1.5e6
print('levels', V((HI/1e6 - D/2.2e6)*560e3 + D), V((HI/1e6 + (HI-D)/2.2e6)*560e3 + D))
print('fixed', S(HI/3.3e6/330e-12), 'total', S((HI-D)/1e6/330e-12), 'envelope', G(1/4.7e6/330e-12),
      'noise high', S(max(0, 6*330/1330 - D)/R1/330e-12))
print('--- fleet: 75k, 0.1 uF')
for r in (40e3, 68e3, 82e3, 100e3): print(int(r), 'charge factor', round((1/r)*1e10))
print('bits:', [(b, round(0.940547*(par(*[x for i, x in enumerate((40e3,68e3,82e3,100e3)) if b >> i & 1])+75e3)*0.1e-6*FS)) for b in range(1,16)],
      'discharge', round(0.693147*75e3*0.1e-6*FS))
print('--- bonus: 100k, 47k, 1 uF:', round(0.693147*147e3*1e-6*FS), round(0.693147*47e3*1e-6*FS), '480 Hz half', round(FS/960))
print('--- filters: fleet', K(100*4.7e-6), K(200*10e-6), 'explosion', K(5600*0.1e-6), K(12400*0.1e-6), 'missile high pass', K(150e3*0.001e-6), 'output', K(100e3*0.1e-6))
print('offsets', V(HI/2.7e6*680e3), V(HI/2.7e6*560e3), 'high', V(HI), 'D', V(D), '3.4V', V(3.4), 'step limit', V(HI-D))
