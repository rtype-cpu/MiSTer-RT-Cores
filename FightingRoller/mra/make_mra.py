#!/usr/bin/env python3
"""Writes the .mra files into ../releases. The ROM tables are in roms.py.

ROM image: 00000 main program (40 KB), 0A000 sound program (4 KB), 0B000 PROMs, 0C000 characters,
12000 road tiles, 18000 road pages (32 KB), 20000 three sets of sprites (3 x 24 KB)."""
import os
from xml.sax.saxutils import escape
from roms import ROMS
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
SIZE = 0x32000
PLACE = [('maincpu', 0), ('audiocpu', 0xA000), ('proms', 0xB000), ('chars', 0xC000), ('road', 0x12000), ('road_layout', 0x18000),
         ('sprites_0', 0x20000), ('sprites_1', 0x26000), ('sprites_2', 0x2C000)]
COIN = '1C/1C,1C/2C,1C/3C,1C/6C,2C/1C,2C/3C,3C/1C,6C/1C'
DIPS = [('Coin A', '0,2', COIN), ('Coin B', '3,5', COIN), ('Freeze', '6', 'Off,On'), ('Invulnerability (test)', '7', 'Off,On'),
        ('Lives', '8,9', '2,3,5,7'), ('Bonus Life', '10,11', 'None,20000,50000,100000'), ('Difficulty', '12,13', 'A,B,C,D'),
        ('Cabinet', '14', 'Upright,Cocktail'), ('Unknown', '15', 'Off,On'),
        ('Test Mode', '16', 'Off,On'), ('Unknown 2', '17', 'Off,On'), ('Unknown 3', '18', 'Off,On')]
# title, set, parent, monitor turned clockwise, maker
GAMES = [('Fighting Roller', 'fightrol', None, 0, 'Kaneko (Taito license)'),
         ('Roller Aces (set 1)', 'rollace', 'fightrol', 0, 'Kaneko (Williams license)'),
         ('Roller Aces (set 2)', 'rollace2', 'fightrol', 1, 'Kaneko (Williams license)')]

def parts(name):
    """List of (name, crc) and numbers of padding bytes."""
    out, at = [], 0
    for region, base in PLACE:
        for n, off, size, crc in ROMS[name][region]:
            assert base + off >= at
            if base + off > at: out.append(base + off - at)
            out.append((n, crc)); at = base + off + size
    if at < SIZE: out.append(SIZE - at)
    return out

def mra(title, name, parent, cw, maker):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>fightingroller</rbf>', '\t<year>1983</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', f'\t<rotation>vertical ({"cw" if cw else "ccw"})</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>8-way</joystick>', '\t<buttons names="Jump,Punch,Start 1P,Start 2P,Coin,Service,Pause" default="A,B,Start,R,Select,,L"></buttons>', '',
         '\t<switches default="00,01,00" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{cw:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part repeat="0x{r:X}">00</part>' if isinstance(r, int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in parts(name)]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
