#!/usr/bin/env python3
"""Prints the constants of rtl/sound_stern.sv from the part values of Stern's
drawing "I/O Sound Board" (Astro Invader manual)."""
from math import exp, log
FS = 49152000 / 256
V = lambda v: round(v * 2**22)              # volts
S = lambda vps: round(vps / FS * 2**22)     # volts per second -> per step
K = lambda tau: round((1 - exp(-1 / (tau * FS))) * 2**24)   # RC curve
R = lambda x: round(x * 2**16)              # gain
par = lambda *r: 1 / sum(1 / x for x in r)
VP, D, HI, OP = 12.0, 0.5, 11.5, 10.5       # supply, LM3900 input, LM3900 high, MC17902 high

print('noise clock: 56k, 560k, 0.01 uF, 74C86')
T, c, r = VP/2, 0.01e-6, 56e3
t = 2*56e3*c*log(3)                         # two inverter oscillator, protected input
print('  2.2 RC:', round(1/t), 'Hz  step', round(1/t/FS*2**24))
print('one-shots: to 12 V, to ground, from the output, C; hold: ground, from the output')
for n, ru, rd, rf, c, hd in (('fire', 820e3, 200e3, 560e3, .22e-6, 470e3),
                             ('invader', 4.7e6, 200e3, 680e3, .22e-6, 200e3),
                             ('explosion', 1.2e6, 470e3, 560e3, 4.7e-6, 470e3)):
    g = 1/ru + 1/rd + 1/rf
    lo, hi, rel = VP/ru/g, (VP/ru + OP/rf)/g, OP*hd/(hd + 1e6)
    print(f'  {n}: low {V(lo)} high {V(hi)} release {V(rel)} k {K(c/g)}  {c/g*log((hi-lo)/(hi-rel))*1e3:.1f} ms')
print('envelopes: charge, discharge, C')
for n, i, r2, c in (('fire', (OP-D)/10e3, 1.5e6, .22e-6), ('invader', (OP-D)/20e3, 1e6, .47e-6), ('ufo destroyed', (VP-D)/101e3, 820e3, 1e-6)):
    dn = (VP-D)/r2
    print(f'  {n}: up {S((i-dn)/c)} down {S(dn/c)}  fade {HI*c/dn*1e3:.0f} ms')
print('sweeps: R to 12 V, R from the output, drive, integrator R, C')
for n, r1, r2, r3, ri, c in (('ufo', 1e6, 120e3, 10e3, 1e6, .22e-6), ('ufo destroyed', 1.5e6, 150e3, 100e3, 1.5e6, 1e-6)):
    g = 1/r1 + 1/r2
    lo, hi = VP/r1/g, (VP/r1 + OP/r2)/g
    dn, up = (VP-D)/ri/c, ((OP-D)/r3 - (VP-D)/ri)/c
    print(f'  {n}: low {V(lo)} high {V(hi)} down {S(dn)} up {S(up)}  fall {(hi-lo)/dn:.3f} s rise {(hi-lo)/up:.3f} s')
print('explosion: store', K(1e3*1e-6), 'fade', K(440e3*1e-6), 'top', V(OP-0.6),
      'gain', R((1+820/1500)/2), 'noise', V(VP*820/1500),
      'filter 560 ohm', K(560*.1e-6), '10k', K(10e3*.1e-6), ' level', R(15.75/(15.75+12.56)))
print('fire gate: charge', K(1e3*.47e-6), 'top', V(VP-.6), 'fade', K(420e3*.47e-6),
      'gain', R(200/420*(1+330/510)), 'oscillator', R(330/510), 'high pass', K(165.75e3*1e-9))
print('mixers: invader', R((1+2.2/3.5+2.2/1.2)/2), 'ufo', R((1+2.2/3.5+2.2/1.2)*200/350), 'triangle', R(2.2/1.2), 'bias', V(VP*2.2/3.5))
print('fleet', K(100*4.7e-6), 'bonus half periods', .693*31e3*.015e-6*FS, .693*30e3*.015e-6*FS, 'output high pass', K(10e3*.1e-6))
b = 50*23/73
print('levels, trimmers open:', {n: R(b/(b+r)) for n, r in dict(fleet=10.2, explosion=12.56, invader=47, ufohit=47, ufo=69, bonus=68, fire=150).items()})
print('OP', V(OP), 'D', V(D), 'diode+D', V(1.0))
