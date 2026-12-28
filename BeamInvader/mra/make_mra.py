#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
e = lambda s: escape(str(s), {'"': '&quot;'})
def dips(bonus, fast): return [('Lives', '0,1', '3,4,5,6'), ('Bonus Life', '2,3', bonus), ('Faster Bombs At', '5,6', fast)]
PAC = [('rom_0', '67e100dd'), ('rom_1', '442bbe98'), ('rom_2', '5d5d2f68'), ('rom_3', '527906b8'), ('rom_4', '920bb3f0')]
# The switch texts follow what the programs do (tested), not MAME: MAME has other bonus values for
# Pacom Invader and World Invader, and other enemy counts for World Invader.
# file, name, set, number, year, maker, parts, switches, default, mameversion
G = [
 ('Beam Invader', 'beaminv', 0, 1979, 'Teknon Kogyo', [('0a', '17503086'), ('1a', 'aa9e1666'), ('2a', 'ebaa2fc8'), ('3a', '4f62c2e6'), ('4a', '3eebf757'), ('5a', 'ec08bc1f')],
  dips('1000,2000,3000,4000', '49 Enemies,39 Enemies,29 Enemies,Never'), '04', '0276'),
 ('Pacom Invader (set 1)', 'pacominv', 1, 1979, 'Pacom Corporation', PAC + [('rom_5', '3f6980e4')], dips('1000,1500,2000,2500', '44 Enemies,39 Enemies,34 Enemies,29 Enemies'), '04', '0276'),
 ('Pacom Invader (set 2)', 'pacominva', 1, 1979, 'Pacom Corporation', PAC + [('5.bin', '72972e81')], dips('1000,1500,2000,2500', '44 Enemies,39 Enemies,34 Enemies,29 Enemies'), '04', '0276'),
 ('CTA Invader', 'ctainv', 2, '19??', 'bootleg (CTA Corporation)', [('0.bin', '363cd088'), ('1.bin', '04057d07'), ('2.bin', '569a3fe9'), ('3.bin', '772db93e'), ('4.bin', 'c9f671d9'), ('5.bin', 'a028342f'), 0x800, ('6.bin', '06dcb63c')],
  dips('1000,1500,2000,2500', '29 Enemies,24 Enemies,19 Enemies,14 Enemies'), '04', '0276'),
 ('World Invader', 'worldinv', 4, '19??', 'bootleg (World Vending)', [('0.e1', 'f42045ab'), ('1.e2', 'c0a20b43'), ('2.e3', 'f0517aa5'), ('3.e5', '07e32db9'), ('4.e6', '3eebf757'), ('5.e7', '1c4f4ef6')],
  dips('1000,2000,3000,4000', '49 Enemies,39 Enemies,29 Enemies,Never'), '04', '0284'),
 ('Dora-chan (Japan)', 'dorachan', 3, 1980, 'Alpha Denshi Co. / Craul Denshi', [('c1.e1', '29d66a96'), ('d2.e2', '144b6cd1'), ('d3.e3', 'a9a1bed7'), ('d4.e5', '099ddf4b'), ('c5.e6', '49449dab'), ('d6.e7', '5e409680'), 0x800, ('c7.e8', 'b331a5ff'), 0x3c00,
  ('d8.rom', '5fe1e731'), ('d9.rom', '338881a8'), ('d10.rom', 'f8c59517'), ('d11.rom', 'c2e0f066'), ('d12.rom', '275e5dc1'), ('d13.rom', '24ccfcf9'), ('d14.rom', 'c0d3ee84')],
  [('Switch 6 (no effect seen)', '5', 'On,Off'), ('Switch 7 (no effect seen)', '6', 'On,Off'), ('Switch 8 (animal moves)', '7', 'On,Off')], 'FF', '0276'),
]
os.makedirs(OUT, exist_ok=True)
for name, s, n, year, maker, parts, sw, df, ver in G:
    dora = n == 3; size = sum(p if isinstance(p, int) else 0x400 for p in parts)
    if s in ('beaminv',): z = 'beaminv.zip'
    else: z = f'{s}.zip' if dora else f'{s}.zip|beaminv.zip'
    x = ['<misterromdescription>', f'\t<name>{e(name)}</name>', f'\t<setname>{s}</setname>', f'\t<mameversion>{ver}</mameversion>', '\t<rbf>BeamInvader</rbf>',
         f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>', f'\t<category>{"Maze" if dora else "Shooter"}</category>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
         '\t<players>2 (alternating)</players>', f'\t<joystick>{"8-way" if dora else "paddle"}</joystick>', '\t<num_buttons>1</num_buttons>',
         '\t<buttons names="Fire,Start 1P,Start 2P,Coin,Pause" default="A,Start,R,Select,L"></buttons>', '', f'\t<switches default="{df}" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(a)}" ids="{e(i)}"/>' for a, b, i in sw]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{n:02X}</part></rom>', f'\t<rom index="0" zip="{z}" md5="none">']
    x += [f'\t\t<part repeat="{p}">00</part>' if isinstance(p, int) else f'\t\t<part name="{p[0]}" crc="{p[1]}"/>' for p in parts]
    if size < 0x8000: x += [f'\t\t<part repeat="{0x8000 - size}">00</part>']
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
