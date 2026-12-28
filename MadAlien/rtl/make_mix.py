#!/usr/bin/env python3
"""Writes mix_table.sv: how much the mixing point of the sound board divides, for each setting of
its switches. Index: {MAME's circuit, PB2, PB1, PB0, PA7, PA4, PA0}. Unit of the conductances: 1/10 kOhm."""
import os
ON, LOAD = .27, 1/100 + 1/235                    # 4066 switch; 100K and the coupling capacitor's 15K + 220K
def par(*r): return 1 / sum(1 / x for x in r)
o = ['// Written by make_mix.py', 'module mix_table(input clk, input [6:0] sel, output reg [29:0] inv, output reg [29:0] gs);', '',
     '// inv: 1 / sum of the conductances, gs: conductance from the capacitor C24. 24 bits of fraction', 'always @(posedge clk) case (sel)']
for i in range(128):
    b = [i >> k & 1 for k in range(7)]
    g = 3/10 + sum(v / (10 + ON * (k if b[6] else 1)) for v, k in zip(b, (1, 16, 128))) + b[3] / (22 + 22/3 + ON) + 1 / (33 + par(33, 22, 33)) + (1/100 if b[6] else LOAD)
    sw = [r for r, k in ((ON, b[4]), (22 + ON, b[5])) if k]
    gs = 1 / ((55 if b[6] else 0) + par(*sw)) if sw else 0
    o.append(f"\t7'd{i}: {{inv, gs}} <= {{30'd{round(2**24 / (10 * (g + gs)))}, 30'd{round(2**24 * 10 * gs)}}};")
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'mix_table.sv'), 'w').write('\n'.join(o + ['endcase', '', 'endmodule', '']))
