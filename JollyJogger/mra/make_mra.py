#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COINS = ','.join(f'{n}c/1cr' for n in range(9, 0, -1)) + ',' + ','.join(f'1c/{n}cr' for n in range(2, 9))
COIN_VALUES = '0,1,2,3,4,5,6,7,15,14,13,12,11,10,9,8'
JOGGER_DIPS = ('92,0F', [('Bonus Life', '0,1', '10000,20000,30000,40000', '3,2,1,0'), ('Free Play', '2', 'Off,On', None),
    ('Timer', '3,4', '2 min 20 sec,2 min 40 sec,3 min,3 min 20 sec', '3,2,1,0'), ('Test Mode', '5', 'Off,On', None),
    ('Flip Screen (upright only)', '6', 'Off,On', None), ('Cabinet', '7', 'Upright,Cocktail', '1,0'),
    ('Coinage', '8,9', '3c/1cr,2c/1cr,1c/1cr,1c/2cr', '0,1,3,2'), ('Lives', '10,11', '3,4,5,6', '3,2,1,0'),
    ('Display Coinage', '12', 'Yes,No', None), ('Display Year', '13', 'Yes,No', None), ('No Hit', '14', 'Off,On', None),
    ('Coin Switches', '15', '2,1', None)])
SPIDERS_DIPS = ('FF,70', [('Coin A', '0,3', COINS, COIN_VALUES), ('Coin B', '4,7', COINS, COIN_VALUES),
    ('Lives', '8,9', '3,4,5,6', None), ('Bonus Life', '10,11', '10000,20000,30000,40000', None),
    ('Display Coinage', '12', 'No,Yes', None), ('Show only 1P Coinage', '13', 'Yes,No', None),
    ('Cabinet', '14', 'Upright,Cocktail', '1,0'), ('Free Play', '15', 'Off,On', None)])
# ROM entries: name, crc[, offset, length]. A number is that many bytes of padding.
# MiSTer skips the names "-" when it hands out the default buttons.
GAMES = [
 ('Jolly Jogger', 'jollyjgr', 0, 1982, 'Taito Corporation', '4-way', JOGGER_DIPS,
  ('-,-,Start 1P,Start 2P,Coin 1,Service,Tilt,Pause,Coin 2', 'Start,R,Select,,,L'),
  [('kd14.8a', '404cfa2b'), ('kd15.8b', '4cdc4c8b'), ('kd16.8c', 'a2fa3500'), ('kd17.8d', 'a5ab8c89'),
   ('kd18.8e', '8547c9a7'), ('kd19.8f', '2d0ed544'), ('kd20.8h', '017a0e5a'), ('kd21.8j', 'e4faed01'),
   ('kd09.1c', 'ecafd535'), 0x800, ('kd10.2c', 'e40fc594'), 0x800, ('kd11.5h', 'd686245c'), ('kd12.7h', 'd69cbb4e'),
   ('kd13.1f', '4f4e4e13', 0, 0x20)]),
 ('Frog & Spiders', 'fspiderb', 1, 1981, 'Taito Corporation (bootleg?)', '2-way', SPIDERS_DIPS,
  ('Fire,Jump,Start 1P,Start 2P,Coin 1,Service,Tilt,Pause,Coin 2', 'A,B,Start,R,Select,,,L'),
  [('1.5l', '3679cab1'), ('7.8j', 'a7d8fc3c'), ('6.8h', '329d4716'), ('7.8j', 'a7d8fc3c'),
   ('5.8f', '0457de7b'), ('4.8e', '26add629'), ('3.8c', 'f74f83d9'), ('2.8b', '6e543acf'),
   ('8.1c', '4e39abad'), ('9.2c', '04dd1604'), ('10.5h', 'd4bce323', 0, 0x800), ('11.7h', '7ab56309', 0, 0x800),
   ('82s123.1f', 'cda6001a')]),
]

def part(r):
    if isinstance(r, int): return f'\t\t<part repeat="0x{r:X}">00</part>'
    cut = f' offset="0x{r[2]:X}" length="0x{r[3]:X}"' if len(r) > 2 else ''
    return f'\t\t<part name="{r[0]}" crc="{r[1]}"{cut}/>'

def mra(title, name, mod, year, maker, stick, dips, buttons, roms):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>jollyjogger</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>',
         f'\t<joystick>{stick}</joystick>', f'\t<buttons names="{e(buttons[0])}" default="{buttons[1]}"></buttons>', '',
         f'\t<switches default="{dips[0]}" base="0">']
    for n, bits, ids, vals in dips[1]:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{name}.zip" md5="none">']
    return '\n'.join(x + [part(r) for r in roms] + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
