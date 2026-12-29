#!/usr/bin/env python3
"""Prints what the game made of each switch setting (runs dips0 to dips7), in the core and in MAME.
usage: switches.py <folder with core/d<n>_00340.ram and mame/fightrol/dips<n>/f00340_ram.bin>"""
import os, re, sys
H = os.path.dirname(os.path.abspath(__file__))
COIN = {0: '1/1', 1: '1/2', 2: '1/3', 3: '1/6', 4: '2/1', 5: '2/3', 6: '3/1', 7: '6/1'}
BONUS = ['none', '20,000', '50,000', '100,000']
print('run    DSW1 DSW2 SYS  lives bonus    level cabinet   coin A coin B cheat  C007 C008 C009  C01B-C01E    C0D2  C000 C001 C002  core and MAME')
for n in range(8):
    v = {'dsw1': 0, 'dsw2': 0, 'sys': 0}
    for l in open(f'{H}/scripts/dips{n}.txt'):
        m = re.match(r'0 (\w+) (\w+)', l)
        if m: v[m[1]] = int(m[2], 16)
    a, b, s = v['dsw1'], v['dsw2'], v['sys']
    c = open(f'{sys.argv[1]}/core/d{n}_00340.ram', 'rb').read()[:0x1000]
    m = open(f'{sys.argv[1]}/mame/fightrol/dips{n}/f00340_ram.bin', 'rb').read()[:0x1000]
    same = 'all 4096 bytes equal' if c == m else f'{sum(x != y for x, y in zip(c, m))} bytes differ'
    print(f"dips{n}  {a:02X}   {b:02X}   {s:02X}   {[2, 3, 5, 7][b & 3]}     {BONUS[b >> 2 & 3]:8} {'ABCD'[b >> 4 & 3]}     {'cocktail' if b & 64 else 'upright':9} {COIN[a & 7]}    {COIN[a >> 3 & 7]}    {'on' if a & 128 else 'off':5}  "
          f"{c[7]:02X}   {c[8]:02X}   {c[9]:02X}    {c[0x1b:0x1f].hex(' ')}  {c[0xd2]:02X}    {c[0]:02X}   {c[1]:02X}   {c[2]:02X}    {same}")
