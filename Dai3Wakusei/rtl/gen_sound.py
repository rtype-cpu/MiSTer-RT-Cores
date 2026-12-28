#!/usr/bin/env python3
"""Writes sound_values.svh, the numbers that rtl/sound.sv and rtl/sn76477.sv count with.

The parts list in MAME's dai3wksi.cpp gives the size of each resistor and capacitor
(two capacitors are 1000 times too small there, see SHOT and MARCH). MAME's sn76477.cpp
has the formulas and the volume curve (both files BSD-3-Clause). Real parts are up to
20 % off, so where a time or a pitch could be measured on the recordings of the board
that MAME uses, the measured one is given here and the calculated one behind it.
"""
import os
RATE = 1_000_000             # steps per second
VOLT = 1 << 28               # one volt
POS = [0]*9 + [.01,.03,.11,.15,.19,.21,.23,.26,.29,.31,.33,.36,.38,.41,.43,.46,.49,.52,.54,.57,.60,.62,.65,.68,.70,.73,.76,.80,.82,.84,.87,.90,.93,.96,.98,1.0]
NEG = [0]*9 + [.01,.02,.09,.13,.15,.17,.19,.22,.24,.26,.28,.30,.32,.34,.37,.39,.41,.44,.46,.48,.51,.53,.56,.58,.60,.62,.65,.67,.69,.72,.74,.76,.78,.81,.84,.85]
SLF_V, AD_V, OS_V = 2.04, 4.44, 2.5     # voltage swing of each capacitor

# os: length of the one-shot, slf: rise and fall time of the slow oscillator, attack and decay
# in seconds. vco: (pitch in Hz at 0.33 V, pitch at 2.37 V, fixed control voltage).
CHIPS = {
 # Ship movement: 1714 Hz from the slow oscillator (200k, 2.2 nF: 1454 Hz)
 'SHIP':   dict(os=.043, slf=(1/3428, 1/3428), attack=.47e-3, decay=.47e-3),
 # Danger warning: 121 Hz (75k, 0.47 uF at the lowest voltage: 124 Hz)
 'DANGER': dict(os=.185, vco=(121, 32, .33), attack=.47e-3, decay=.02),
 # Invader hit: the voltage comes from hit_pitch in sound.sv
 'HIT':    dict(vco=(3984, 820, 0), attack=.47e-3, decay=.47e-3),
 # Planet explosion: noise through 330k and 470 pF. The clock that fits the recording is half
 # of what the formula gives for 47k
 'PLANET': dict(os=.45, attack=4.7e-3, decay=2.45, noise=12.5e3, filter=330e3*470e-12),
 # Invader movement: sweep of 0.092 + 0.111 s (150k, 1 uF: 0.090 + 0.083 s)
 'MARCH':  dict(os=.195, slf=(.092, .111), vco=(3560, 733, 0), attack=.47e-3, decay=5.6e-3),
 # Shot: gate and sweep of 0.0315 + 0.0308 s (100k, 0.47 uF: 0.029 + 0.027 s)
 'SHOT':   dict(os=.057, slf=(.0315, .0308), vco=(3623, 773, 1.518), attack=.047, decay=.83),
}

def step(volts, seconds): return max(1, min(4 * VOLT, round(volts / seconds / RATE * VOLT)))

def values(c):
    up, down = c.get('slf', (0, 0))
    f_low, f_high, fixed = c.get('vco', (0, 0, 0))
    r = dict(OS_UP=step(OS_V, c['os']) if 'os' in c else 0, SLF_UP=step(SLF_V, up) if up else 0, SLF_DOWN=step(SLF_V, down) if down else 0)
    if f_low:                # half a period is (control voltage + a fixed part) / slope
        slope = 2 * SLF_V / (1/f_high - 1/f_low)
        r.update(VCO_STEP=step(slope, 1), VCO_SWING=round((slope / f_low / 2 - .33) * VOLT), VCO_VOLTS=round(fixed * VOLT))
    if 'noise' in c:
        r.update(NOISE_STEP=round(c['noise'] / RATE * (1 << 24)), NF_RATE=round(65536 / RATE / c['filter']))
    r.update(AD_UP=step(AD_V, c['attack']), AD_DOWN=step(AD_V, c['decay']))
    return r

def volts_for(chip, seconds):       # control voltage that gives a period
    v = values(CHIPS[chip])
    return round(seconds / 2 * RATE * v['VCO_STEP'] - v['VCO_SWING'])

if __name__ == '__main__':
    keys = 'OS_UP SLF_UP SLF_DOWN VCO_STEP VCO_SWING VCO_VOLTS NOISE_STEP NF_RATE AD_UP AD_DOWN'.split()
    o = ['// Made by gen_sound.py, where the part values and formulas are.']
    for name, c in CHIPS.items():
        v = values(c)
        o += [f"localparam [31:0] {name}_{k} = 32'd{v.get(k, 0)};" for k in keys]
    # Period of the hit sound: 547 us after a long rest, on the way to 1838 us, off at 1000 us
    o += [f"localparam [31:0] HIT_{n} = 32'd{volts_for('HIT', t)};" for n, t in (('REST', 547e-6), ('GOAL', 1838e-6), ('STOP', 1000e-6))]
    lv = lambda t: ','.join(f"15'd{round(16384 * x)}" for x in (t + [t[-1]]*64)[:64][::-1])
    o += [f"localparam [959:0] LEVEL_HIGH = {{{lv(POS)}}};", f"localparam [959:0] LEVEL_LOW = {{{lv(NEG)}}};"]
    open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sound_values.svh'), 'w').write('\n'.join(o) + '\n')
