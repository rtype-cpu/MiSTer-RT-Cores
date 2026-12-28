#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
BUTTONS = 'Pon,Chi,Kan,Reach,Ron,Start 1P,Coin,Start 2P,Pause,Service,Test,Credit Clear,Memory Reset,Analyzer'
DIPS = [('Difficulty', '0,2', '8 (Hard),7,6,5,4,3,2,1 (Easy)'), ('Coinage', '3', '1 Coin/2 Credits,1 Coin/1 Credit'), ('Flip Screen', '4', 'On,Off'),
        ('Demo Sounds', '5', 'On,Off'), ('Game Sounds', '6', 'On,Off')]
GAMES = {
 'msjiken': ('Mahjong Satsujin Jiken (Japan 881017)', 0, 'Button 1 / Tile,Button 2,', 'A,B,X,Y,L,R,R2,Start,Select,L2,R3',
  DIPS + [('Control Type', '7', 'JAMMA,ROYAL')],
  [('msjn_11', '723499ef'), ('msjn_12', '810e299e'), 0x10000, ('msjn_01', '42dc6211'), ('msjn_02', '3bc29b14'), ('msjn_03', '442c838d'), ('msjn_04', '42aff870'),
   ('msjn_05', '50735648'), ('msjn_06', '76b72d64'), ('msjn_07', 'aabd0c75'), ('msjn_08', 'c87ef18a'), ('msjn_10r', '274700d2'), ('msjn_10', '4c1deff9'), ('msjn_04r', 'cac5a5cf'),
   ('msjn_05r', 'a2200fb2'), ('msjn_06r', '528061b1'), ('msjn_07r', 'd2d2dae6'), ('msjn_08r', 'dec0e799'), ('msjn_09r', '552167d9'), ('msjn_09', 'df62249e'), ('msjn_09', 'df62249e')]),
 'telmahjn': ('Telephone Mahjong (Japan 890111)', 1, 'Tile,-,', 'A,X,Y,L,R,R2,Start,Select,L2,R3', DIPS,
  [('telm_03', '851bff09'), ('telm_02', '5b278b68'), ('telm_01', '06f00282')] +
  [(f'telm_{n:02d}', c) for n, c in enumerate('54114564 369b2c83 790e8016 55ee68e8 f0928fb0 ecc99d13 2036f1bd 1cc59a34 ea719867 e23049d2 61e773c0 c062cf30 ceb37abd 5e0cab0c 8ca01f4e 07362f98'.split(), 4)] +
  [('telm_m1', '2199e3e9', 0x20000)]),
}
e = lambda s: escape(str(s), {'"': '&quot;'})
os.makedirs(OUT, exist_ok=True)
for name, (title, mod, first, default, dips, roms) in GAMES.items():
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>',
         '\t<mameversion>0276</mameversion>', '\t<rbf>msjiken</rbf>', '\t<year>1988</year>', '\t<manufacturer>Nichibutsu</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
         '\t<players>2 (alternating)</players>', '\t<joystick>4-way</joystick>', '\t<special_controls>mahjong panel</special_controls>', '\t<num_buttons>2</num_buttons>',
         f'\t<buttons names="{first}{BUTTONS}" default="{default}"></buttons>', '', '\t<switches default="9F" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in dips]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{name}.zip" md5="none">']
    for r in roms:
        if isinstance(r, int): x.append(f'\t\t<part repeat="0x{r:X}">00</part>')
        else: x.append(f'\t\t<part name="{r[0]}.bin" crc="{r[1]}"' + (f' offset="0x{r[2]:X}"' if len(r) > 2 else '') + '/>')
    x += ['\t</rom>', '</misterromdescription>', '']
    open(os.path.join(OUT, title + '.mra'), 'w').write('\n'.join(x))
