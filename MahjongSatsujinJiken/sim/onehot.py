#!/usr/bin/env python3
"""onehot.py file.v: GHDL turns every VHDL case into a compare with one-hot words. This makes them
compares with the number of the bit, which Verilator can do much faster. Same function."""
import re, sys
L = open(sys.argv[1]).read().split('\n'); n = 0; i = 0
while i < len(L):
    m = re.match(r'(\s*)case \((\w+)\)$', L[i])
    if m:
        j = i + 1; ok = []; w = 0
        while not L[j].strip().startswith('endcase'):
            q = re.match(r"(\s*)(\d+)'b([01]+):(.*)$", L[j])
            if q: w = int(q[2]); ok.append((j, q))
            j += 1
        if w >= 5 and all(q[3].count('1') == 1 for _, q in ok) and any('default' in l for l in L[i:j]):
            L[i] = f"{m[1]}case ($countones({m[2]} - {w}'d1))"; n += 1
            for k, q in ok: L[k] = f"{q[1]}{w - 1 - q[3].index('1')}:{q[4]}"
        i = j
    i += 1
open(sys.argv[1], 'w').write('\n'.join(L)); print(n, 'cases')
