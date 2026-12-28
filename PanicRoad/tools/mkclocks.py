#!/usr/bin/env python3
"""Makes core/rtl/v30_table.svh from the clock counts of the V30 in MAME's necinstr.hxx: base, more with memory, more at an odd address"""
import re
s = open('ref/nec/necinstr.hxx').read()
def table(V20):
    T = {}; c = 0 if V20 else 1
    for m in re.finditer(r'^OP\( 0x(\w\w), *(\w+) *\)(.*?)(?=^OP\(|\Z)', s, re.S | re.M):
        op, t = int(m[1], 16), m[3]; n = lambda q: [int(x) for x in re.findall(r'\d+', q)]
        if (r := re.search(r'CLKR\(([^)]*)\)', t)): v = n(r[1]); T[op] = (v[6], v[3 + c] - v[6], v[c] - v[3 + c])
        elif (r := re.search(r'CLKM\(([^)]*)\)', t)): v = n(r[1]); T[op] = (v[c], v[3 + c] - v[c], 0)
        elif (r := re.search(r'CLKW\(([^)]*)\)', t)): v = n(r[1].split('m_EA')[0].split('Wreg')[0]); T[op] = (v[3 + c], 0, v[c] - v[3 + c])
        elif (r := re.search(r'CLKS\(([^)]*)\)', t)): T[op] = (n(r[1])[c], 0, 0)
        elif (r := re.search(r'CLK\((\d+)\)|m_icount-=(\d+)', t)): T[op] = (int(r[1] or r[2]), 0, 0)
        else: T[op] = (2, 0, 0)
    # the ones with cases of their own, see v30_pace.sv
    T[0x0F] = (0, 0, 0); T[0xF2] = T[0xF3] = (2, 0, 0)
    for o in range(0x70, 0x80): T[o] = (4, 0, 0)
    for o in range(0xE0, 0xE4): T[o] = (5, 0, 0)
    for o in (0x80, 0x82): T[o] = (4, 14, 0)
    for o in (0x81, 0x83): T[o] = (4, 22, 0) if V20 else (4, 14, 8)
    for o in (0xF6, 0xF7, 0xFF): T[o] = (2, 0, 0)
    T[0xC6] = (4, 7, 0); T[0xC7] = (4, 11, 0); T[0xFE] = (2, 14, 0)
    for o in (0x6C, 0x6D, 0x6E, 0x6F, 0xA4, 0xA5, 0xA6, 0xA7, 0xAA, 0xAB, 0xAC, 0xAD, 0xAE, 0xAF): T[o] = (0, 0, 0)
    T[0xF4] = (2, 0, 0)
    if V20: T[0xCF] = (51, 0, 0)     # MAME adds the clocks of popf
    g = {}
    for o in range(256): g.setdefault(T.get(o, (10, 0, 0)), []).append(o)
    out = ['function automatic [15:0] v30_table(input [7:0] op);', '\tcase (op)']
    for v, o in sorted(g.items(), key=lambda q: len(q[1])):
        out.append('\t' + ('default' if o == max(g.values(), key=len) else ', '.join(f"8'h{x:02X}" for x in o)) + f": v30_table = {{6'd{v[0]}, 6'd{v[1]}, 4'd{v[2]}}};")
    return out + ['\tendcase', 'endfunction']
open('core/rtl/v30_table.svh', 'w').write('\n'.join(['// Clocks of the V30 for each instruction: without memory, more with memory, more for a word at an odd address.',
    '// Made by a program from the counts in MAME (necinstr.hxx, Bryan McPhail, BSD-3-Clause).', '`ifdef MAME_RULES', '// MAME runs the game on a V20, so this is for the comparison']
    + table(True) + ['`else'] + table(False) + ['`endif', '']))
