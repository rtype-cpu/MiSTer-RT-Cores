#!/usr/bin/env python3
"""Constants of rtl/analog.sv from the part values of the 59MC07 drawing."""
from math import pi, sqrt, exp
DT = 256 / 48e6
def k(tau, bits): return round((1 - exp(-DT/tau)) * 2**bits)
print('resonators: R to ground, 1M, two C')
for n, r, c in (('bongo 1', 1e3, .01e-6), ('bongo 2', 470, .033e-6), ('bongo 3', 220, .1e-6), ('cymbal', 820, 5600e-12)):
    f = 1 / (2*pi*c*sqrt(r*1e6)); tau = c*1e6
    print(f'  {n}: {f:.0f} Hz {tau*1e3:.1f} ms  turn {round(2*pi*f*DT*2**18)}  decay {k(tau, 26)}  hit {4.5*2200e-12*2300/(r*c):.2f} V')
print('envelopes, 0.47 uF:', {r: k(r*.47e-6, 26) for r in (22e3, 47e3, 220e3, 660e3)}, '0.94 uF', k(660e3*.94e-6, 26))
print('one-shots, 0.37 RC: bass', round(.37*47e3*4.7e-6/DT), 'cymbal', round(.37*47e3*.22e-6/DT))
print('cymbal high pass: on', k(.01e-6*1320, 18), 'off', k(.01e-6*11320, 18), 'level off', round(1320/11320*2**18), 'drive', round(DT/(820*5600e-12)*2**16))
print('hi-hat: 1/Rs+1/Rb, 5K and 13.2K:', 1/(1/5e3+1/13.2e3), ' dt/C', DT/5600e-12, ' dt/L', DT/33e-3, ' high pass', k(4700*.01e-6, 18))
print('music high pass 306 Hz:', k(1/(2*pi*306), 18))
for c in (.01e-6, .015e-6, 3300e-12, .022e-6, 2200e-12, 5600e-12): print('dac', c, round(DT/1e4/c*2**18))
v = [1/82, 1/39, 1/22, 1/10]
print('volume:', [round(sum(v[i] for i in range(4) if b >> i & 1)*82*16) for b in range(16)])
par = lambda *r: 1/sum(1/x for x in r)
M = .47
print('bongo volume', [round(22/(9.4+r)*M, 3) for r in (39, 22, par(39, 22))], 'cymbal', [round(22/(4.7+r)*M, 3) for r in (104, 47, par(104, 47))])
