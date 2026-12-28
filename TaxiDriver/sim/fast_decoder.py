#!/usr/bin/env python3
"""Simulation speed only. The instruction decoder of the T80 has 25 input bits and
no memory. This takes it out of obj/cpu/T80pa.v into a model of its own
(mcode.v), and puts a module in its place that remembers what that model said
for each input. The result: obj/cpu/fast/T80pa.v, mcode.v, mcode.cpp."""
import os, re
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'obj', 'cpu')
s = open(here + '/T80pa.v').read(); out = here + '/fast'; os.makedirs(out, exist_ok=True)
m = re.search(r'^module (t80_mcode\w*)\n(.*?)^endmodule\n', s, re.S | re.M)
name, body = m[1], m[2]
ports = re.findall(r'(input|output)\s+(?:\[(\d+):0\]\s*)?(\w+)', body[:body.index(');')])
ins  = [(n, int(w or 0) + 1) for d, w, n in ports if d == 'input']
outs = [(n, int(w or 0) + 1) for d, w, n in ports if d == 'output']
ni, no = sum(w for _, w in ins), sum(w for _, w in outs)
assert ni < 32 and no <= 96, (ni, no)
rng = lambda w: f'[{w-1}:0] ' if w > 1 else ''
decl = ', '.join([f'input {rng(w)}{n}' for n, w in ins] + [f'output {rng(w)}{n}' for n, w in outs])
cat = lambda l: '{' + ', '.join(n for n, _ in l) + '}'
open(out + '/mcode.v', 'w').write(m[0] + f'''
module mcode (input [{ni-1}:0] i, output [{no-1}:0] o);
{"".join(f"wire {rng(w)}{n};{chr(10)}" for n, w in ins + outs)}assign {cat(ins)} = i;
assign o = {cat(outs)};
{name} u ({", ".join(f".{n}({n})" for n, _ in ins + outs)});
endmodule
''')
fast = f'''import "DPI-C" pure function void t80_decode(input bit [31:0] i, output bit [95:0] o);
module {name} ({decl});
bit [95:0] o;
always_comb t80_decode({{{32-ni}'d0, {cat(ins)[1:-1]}}}, o);
assign {cat(outs)} = o[{no-1}:0];
endmodule
'''
open(out + '/T80pa.sv', 'w').write(s[:m.start()] + fast + s[m.end():])
open(out + '/mcode.cpp', 'w').write('''#include "Vmcode.h"
#include "svdpi.h"
#include <cstdint>
#include <cstring>
struct Entry { uint32_t key, o[3]; };
static Entry *cache; static Vmcode *model;
extern "C" void t80_decode(const svBitVecVal *i, svBitVecVal *o) {
	if (!cache) { cache = new Entry[1 << 16]; memset(cache, 0xff, sizeof(Entry) << 16); model = new Vmcode; }
	uint32_t k = *i; Entry &e = cache[(k ^ k >> 13) & 0xffff];
	if (e.key != k) { model->i = k; model->eval(); memset(e.o, 0, 12); memcpy(e.o, &model->o, sizeof model->o < 12 ? sizeof model->o : 12); e.key = k; }
	o[0] = e.o[0]; o[1] = e.o[1]; o[2] = e.o[2];
}
''')
print(ni, 'bits in,', no, 'bits out')
