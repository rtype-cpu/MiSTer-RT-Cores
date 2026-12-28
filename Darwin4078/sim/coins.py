#!/usr/bin/env python3
"""coins.py <tb prefix> : frames at which the credit counter (1b63) changes"""
import sys, numpy as np
r = np.fromfile(sys.argv[1] + '.ram', np.uint8).reshape(-1, 0x1100)[:, 0x1b63 - 0x1000 + 0x100]
print('credits:', ' '.join(f'{i}:{r[i]:02x}' for i in range(1, len(r)) if r[i] != r[i - 1]))
