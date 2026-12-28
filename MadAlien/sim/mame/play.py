#!/usr/bin/env python3
"""play.py SEED FRAMES PLAYERS > SCRIPT: a random player for run.sh. Three coins, start now and again, drives and
fires; with 2 players each has the own stick."""
import random, sys
seed, frames, players = map(int, sys.argv[1:4]); r = random.Random(seed); ev = []
for i in range(3): ev += [(90 + 30 * i, 'coin', 1), (96 + 30 * i, 'coin', 0)]
start = 0x40 if players == 2 else 0x20; f = 200
while f < frames:
    press = (f - 200) % 1000 < 12
    for p in ('p1', 'p2')[:players]:
        v = r.choice([1, 2, 4, 8, 0, 1, 2, 5, 6, 9, 10]) | (0x10 if r.random() < .6 else 0)
        ev.append((f, p, v | (start if press and p == 'p1' else 0)))
    f += r.choice([6, 9, 14, 22]) if not press else 12
for e in sorted(ev, key=lambda e: e[0]): print(e[0], e[1], hex(e[2]))
