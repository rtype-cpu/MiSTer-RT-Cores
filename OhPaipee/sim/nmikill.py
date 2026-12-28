#!/usr/bin/env python3
"""nmikill.py T80pa.v : adds an input that takes back an NMI the processor has seen but not answered (only for the comparison with MAME)"""
import re, sys
p = sys.argv[1]; s = open(p).read()
q = re.search(r"assign nmi_s = (\w+); // \(signal\)", s)[1]
s, n = re.subn(r"^(\s*)" + q + r" <= (.*);$", rf"\1{q} <= nmi_kill ? 1'b0 : \2;", s, flags=re.M); assert n >= 1, n
for m in ('t80_0_1_0_1_2_3_4_5_6_7', 'T80pa_core'):
    i = s.index('module ' + m); j = s.index('(', i); s = s[:j + 1] + 'input nmi_kill, ' + s[j + 1:]
i = s.index('module T80pa_core'); k = re.search(r"t80_0_1_0_1_2_3_4_5_6_7 u0 \(", s[i:]); s = s[:i + k.end()] + '.nmi_kill(nmi_kill), ' + s[i + k.end():]
open(p, 'w').write(s)
