#!/usr/bin/env python3
"""Writes the .mra files into the folder given. All facts about the games are in this file."""
import os, sys
from xml.sax.saxutils import escape
SPARE = [(f'Unknown P{p} {b}', str(8 + 3 * (p - 1) + b - 1), 'On,Off') for p in (1, 2) for b in (1, 2, 3)]
SEXY_DIPS = [('Difficulty', '0,2', 'Hardest,Easy,Easy (2),Easiest,Harder,Easiest (2),Hard,Normal'),
             ('Coinage', '3,4', '1 Coin/2 Credits,3 Coins/1 Credit,2 Coins/1 Credit,1 Coin/1 Credit'),
             ('Unused SW1:3', '5', 'On,Off'), ('Display Numbers on Tiles', '6', 'Off,On')] + SPARE
OTHER = '340edac9 25f76d7f 3a3dda85 d0428a82 2d2e4df2 283ba870 a78310f4 b20fabd2 e4aa16bc cd8b6b5d'.split()
GAMES = {
 'pzlestar': ('Puzzle Star (Sang Ho Soft)', 1991, 'pzlestar.zip', 0,
  [('Difficulty', '0,1', 'Hardest,Hard,Normal,Easy'), ('Coinage', '2,3', '3 Coins/1 Credit,2 Coins/1 Credit,1 Coin/2 Credits,1 Coin/1 Credit'),
   ('Unknown SW1:4', '4', 'On,Off'), ('Unknown SW1:3', '5', 'On,Off'), ('Display Numbers on Tiles', '6', 'Off,On')] + SPARE,
  list(zip(['rom%02d.bin' % i for i in (1, 2, 3, 4, 5, 6, 8, 7, 9, 10, 11, 12, 13)],
   '0b327a3b dc859437 f92b5624 929e7491 8c6f71e5 84599227 18d2bfe2 6f64cc35 19a31115 c003328b d36c1f92 baa82727 8b4b6a2c'.split()))),
 'sexyboom': ('Sexy Boom', 1992, 'sexyboom.zip', 1, SEXY_DIPS, [('rom1.bin', '7827a079'), ('rom2.bin', '7028aa61')] + [('rom%d.bin' % (i + 3), c) for i, c in enumerate(OTHER)]),
 'sprpuzzle': ('Super Puzzle (Sang Ho Soft)', 1991, 'sprpuzzle.zip|sexyboom.zip', 1, SEXY_DIPS,
  [('01.rom1', 'c494d996'), ('02.rom2', '7ee2974e')] + [('%02d.rom%d' % (i + 3, i + 3), c) for i, c in enumerate(OTHER)]),
}
e = lambda s: escape(str(s), {'"': '&quot;'})
os.makedirs(sys.argv[1], exist_ok=True)
for name, (title, year, zips, kind, dips, roms) in GAMES.items():
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', '\t<mameversion>0276</mameversion>', '\t<rbf>pzlestar</rbf>',
         f'\t<year>{year}</year>', '\t<manufacturer>Sang Ho Soft</manufacturer>', '\t<category>Puzzle (adults only)</category>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>', '\t<players>2 (alternating)</players>',
         '\t<joystick>4-way</joystick>', '\t<num_buttons>0</num_buttons>',
         '\t<buttons names="Start 1P,Start 2P,Coin 1,Coin 2,Pause" default="Start,X,Select,R,L"></buttons>', '', '\t<switches default="3F,3F" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in dips]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{kind:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in roms] + ['\t</rom>', '</misterromdescription>', '']
    open(os.path.join(sys.argv[1], title + '.mra'), 'w').write('\n'.join(x))
