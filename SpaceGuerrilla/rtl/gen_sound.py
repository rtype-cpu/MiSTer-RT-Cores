#!/usr/bin/env python3
"""Writes sound_values.svh, the numbers for rtl/sn76477.sv (1 volt = 2^28, 1 MHz steps).
Formulas and the volume curve are from MAME's sn76477.cpp (BSD-3-Clause). The part values are
those that MAME's spaceg.cpp borrows from Space Invaders: slow oscillator 1 uF and 120k (5.3 Hz),
VCO 0.1 uF and 8.2k (0.64 / RC = 780 Hz at the highest voltage). The real ones are unknown."""
import os
VOLT = 1 << 28
POS = [0]*9 + [.01,.03,.11,.15,.19,.21,.23,.26,.29,.31,.33,.36,.38,.41,.43,.46,.49,.52,.54,.57,.60,.62,.65,.68,.70,.73,.76,.80,.82,.84,.87,.90,.93,.96,.98,1.0]
NEG = [0]*9 + [.01,.02,.09,.13,.15,.17,.19,.22,.24,.26,.28,.30,.32,.34,.37,.39,.41,.44,.46,.48,.51,.53,.56,.58,.60,.62,.65,.67,.69,.72,.74,.76,.78,.81,.84,.85]
step = lambda volts, seconds: round(volts / seconds / 1e6 * VOLT)
high = .64 / (.1e-6 * 8.2e3); low = high * 4.86        # pitch at 2.37 V and 0.33 V
half = .5 / (.64 / (1e-6 * 120e3))                     # half a period of the slow oscillator
slope = 2 * 2.04 / (1 / high - 1 / low)
v = dict(BOSS_SLF=step(2.04, half), BOSS_VCO_STEP=step(slope, 1), BOSS_VCO_SWING=round((slope / low / 2 - .33) * VOLT), BOSS_ATTACK=step(4.44, .47e-3))
o = ['// Made by gen_sound.py'] + [f"localparam [31:0] {k} = 32'd{n};" for k, n in v.items()]
lv = lambda t: ','.join(f"15'd{round(16384 * x)}" for x in (t + [t[-1]]*64)[:64][::-1])
o += [f"localparam [959:0] LEVEL_HIGH = {{{lv(POS)}}};", f"localparam [959:0] LEVEL_LOW = {{{lv(NEG)}}};"]
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sound_values.svh'), 'w').write('\n'.join(o) + '\n')
