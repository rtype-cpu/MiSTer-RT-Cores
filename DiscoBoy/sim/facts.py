#!/usr/bin/env python3
"""facts.py <mame prefix> ... : which parts of the video memories the program really uses"""
import sys, gzip, collections
import numpy as np
R = 22528
for p in sys.argv[1:]:
    x = np.frombuffer(gzip.open(p + '.ram.gz').read(), np.uint8); x = x[:len(x) // R * R].reshape(-1, R)
    t = x[:, 0:4096:2] | x[:, 1:4096:2].astype(np.uint16) << 8; at = x[:, 4096:6144]; s = x[:, 6144:10240].reshape(-1, 128, 32); g = x[:, 14336 + 0x190d]
    v = np.zeros(2048, bool); v.reshape(32, 64)[1:31, 8:56] = 1
    same = (s[:, :, 16] == s[:, :, 0]) & (s[:, :, 17] == (0xF1 - s[:, :, 2].astype(int)) % 256) & (s[:, :, 18] == (s[:, :, 3].astype(int) + 8) % 256)
    print(p, len(x), 'frames; tile 2000:', int((t[:, v] == 0x2000).sum()), ' above 3fff:', int((t[:, v] > 0x3fff).sum()), ' colour bit 7:', int((at[:, v] > 127).sum()),
          '; last sprite', collections.Counter(map(bytes, s[:, 127, :4])).most_common(3), '; second form equal %.4f' % same.mean(), '; port 01 kept at', [f'{a:02x}' for a in np.unique(g)])
    a = np.concatenate([s[:-1, :, 0:1], (0xF1 - s[:-1, :, 2:3].astype(int)) % 256, (s[:-1, :, 3:4].astype(int) + 8) % 256, s[:-1, :, 1:2] ^ ((s[:-1, :, 3:4] > 247) * 16).astype(np.uint8)], 2)
    e = (a == s[1:, :, 16:20]).all(2); print('   first form is the second form of the next picture: %.5f of the entries, pictures with all: %d of %d' % (e[60:].mean(), e[60:].all(1).sum(), len(e) - 60))
