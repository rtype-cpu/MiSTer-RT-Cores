#!/usr/bin/env python3
"""order.py MAME_PREFIX CORE_PREFIX: every write of the sound CPU to the sound chip against one with the same value
within 1 ms. An interrupt that falls between two other instructions swaps neighbours. For runs without freeze=1"""
import sys
A, B = [[(l.split()[2:4], float(l.split()[4])) for l in open(p + '.wr') if ' s ' in l] for p in sys.argv[1:3]]
end = min(A[-1][1], B[-1][1]) - .001; j = 0; free = [True] * len(B); ok = moved = 0; lost = []
n = sum(t < end for _, t in A)
for i, (v, t) in enumerate(A[:n]):
    while j < len(B) and B[j][1] < t - .001: j += 1
    k = j
    while k < len(B) and B[k][1] < t + .001 and not (free[k] and B[k][0] == v): k += 1
    if k < len(B) and B[k][1] < t + .001: free[k] = False; ok += 1; moved += k != i
    else: lost.append((i, v, t))
extra = sum(f and t < end - .001 for f, (_, t) in zip(free, B))
print(f'{sys.argv[1]}: {ok} of {n} sound writes found within 1 ms, {moved} at another place in the order, {extra} only in the core', lost[:5])
