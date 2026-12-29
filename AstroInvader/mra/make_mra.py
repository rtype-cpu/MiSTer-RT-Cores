#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# default byte, then (name, bits, choices, values). Bit 2 (Space Intruder: 7) is
# the cabinet jumper, it is not one of the board's switches.
CAB = ('Cabinet', '2', 'Upright,Cocktail', None)
KAMI = ('8B', [('Lives', '0,1', '6,4,5,3', None), ('Bonus Life', '3,7', '20000,15000,10000,5000', '0,1,16,17'), CAB])
ASTRO = ('02', [('Lives', '0', '3,4', None), ('Bonus Life', '1', '20000,10000', None),
    ('Coinage', '3,7', '1 Coin/1 Credit,1 Coin/2 Credits,2 Coins/1 Credit,3 Coins/1 Credit', '0,1,16,17'), CAB])
KING = ('00', [('Lives', '0,1', '3,4,5,6', None), ('Bonus Life', '3', '2000,1000', None), ('Coin Info', '7', 'On,Off', None), CAB])
INTR = ('00', [('Lives', '1,2', '3,5,4,5 (same)', None), ('Coinage', '3', '1 Coin/1 Credit,1 Coin/2 Credits', None), ('Cabinet', '7', 'Upright,Cocktail', None)])
INTRJ = ('00', [('Lives', '1', '3,5', None), INTR[1][1], INTR[1][2]])

AI = [f'ai_cpu_{n}.rom' for n in range(1, 8)]
K2 = [f'killer2_{n}.bin' for n in range(1, 8)]
GAMES = [  # title, set, parent, board, year, maker, dips, rotation, ROMs (name crc), bytes to fill, PROM
 ('Kamikaze', 'kamikaze', None, 0, 1980, 'Konami (Leijac Corporation license)', KAMI,
  [('km01', '8aae7414'), ('km02', '6c7a2beb'), ('km03', '3e8dedb6'), ('km04', '494e1f6d')], 0, ('ai_vid_c.rom', 'b45287ff')),
 ('Astro Invader', 'astinvad', 'kamikaze', 0, 1980, 'Konami (Stern Electronics license)', ASTRO,
  list(zip(AI, '20e3ec41 e8f1ab55 a0092553 be14185c fee681ec eb338863 16dcfea4'.split())), 0x400, ('ai_vid_c.rom', 'b45287ff')),
 ('Astro Invader (bootleg)', 'astinvadb', 'kamikaze', 0, 1980, 'bootleg', ASTRO,
  list(zip(K2, '20e3ec41 581625cf 7ea9b6d6 0d305d5f fee681ec eb338863 9e2d279d'.split())), 0x400, ('killer2_1-8.bin', 'd62a3e62')),
 ('Kosmo Killer', 'kosmokil', 'kamikaze', 0, 1980, 'bootleg (BEM)', KAMI,
  list(zip('1.bin us1-2.bin si1-3.bin ib1-4.bin bi1-5.bin il1-6.bin li1-7.bin'.split(), '8d851fb2 786599d2 12621222 a5c56156 5e8b2b6f a076de05 ee9adb63'.split())), 0x400, ('40.bin', 'd62a3e62')),
 ('Beta Force', 'betafrce', 'kamikaze', 0, 1980, 'bootleg (Omni)', KAMI,
  list(zip('b1 2k 3k 4k 5k 6k 7k'.split(), 'd5e4ce6b 786599d2 12621222 0c5b8988 5e8b2b6f 20cd429b 637bf292'.split())), 0x400, ('40.bin', 'd62a3e62')),
 ('Space King 2', 'spcking2', None, 1, 1979, 'Konami', KING,
  list(zip([f'{n}.bin' for n in range(1, 7)], '716fe9e0 6f6d4e5c 2ab1c280 07ba1f21 b084c074 b53d7791'.split())), 0x800, ('c.bin', 'd27fe595')),
 ('Space Intruder', 'spaceint', None, 2, 1980, 'Shoei', INTR,
  list(zip('123456', '184314d2 55459aa1 9d6819be 432052d4 c6cfa650 c7ccf40f'.split())), 0x800, ('clr', '13c1803f')),
 ('Space Intruder (Japan)', 'spaceintj', 'spaceint', 2, 1980, 'Shoei', INTRJ,
  list(zip('3j 3f 3e 3d'.split(), 'b26c57a1 bac8b96c 346125f3 3a3a261f'.split())), 0, ('clr', '13c1803f')),
]

def mra(title, name, parent, board, year, maker, dips, roms, fill, prom):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>astroinvader</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', f'\t<rotation>vertical ({"cw" if board == 2 else "ccw"})</rotation>',
         '\t<players>2 (alternating)</players>', '\t<joystick>2-way</joystick>',
         '\t<buttons names="Fire,Start 1P,Start 2P,Coin,Pause" default="A,Start,R,Select,L"></buttons>', '', f'\t<switches default="{dips[0]}" base="0">']
    for n, bits, ids, vals in dips[1]:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{board:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{e(n)}" crc="{c}"/>' for n, c in roms]
    if fill: x.append(f'\t\t<part repeat="0x{fill:X}">00</part>')
    x += [f'\t\t<part name="{prom[0]}" crc="{prom[1]}"/>', '\t</rom>', '</misterromdescription>', '']
    return '\n'.join(x)

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
