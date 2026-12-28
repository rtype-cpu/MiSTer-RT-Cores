#!/usr/bin/env python3
"""make_play.py seed last_frame [two]: a play script for tb and cap.lua, on the standard output"""
import random, sys
r = random.Random(int(sys.argv[1])); last = int(sys.argv[2]); two = len(sys.argv) > 3
print('300 sys 0x6F\n306 sys 0x7F\n330 sys 0x6F\n336 sys 0x7F'); print(f'400 sys {0x7D if two else 0x7E:#x}\n410 sys 0x7F')
f = 480                              # sticks: 1 down 2 up 4 left 8 right, the sword in the low half
while f < last:
    move = r.choice([8, 8, 8, 0, 4, 2, 1]); hit = r.choice([0, 8, 8, 4, 2, 1])
    v = 255 ^ (move << 4 | hit); print(f'{f} p1 {v:#x}'); 
    if two: print(f'{f} p2 {v:#x}')
    f += r.randint(6, 40)
