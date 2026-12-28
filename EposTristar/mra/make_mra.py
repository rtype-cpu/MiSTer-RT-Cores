#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# (name, bits, choices, values)
COIN = ('Coinage', '0', '1c/1cr,1c/2cr', None)
LIVES = ('Lives', '4,6', '3,4,5,6', '0,1,4,5')
LEVEL8 = '1 (Easy),2,3,4,5,6,7,8 (Hard)'
DEMO8 = ('Demo Sounds', '7', 'On,Off', None)
MEGADON = ('28', [COIN, LIVES, ('Fuel Consumption', '1', 'Slow,Fast', None), ('Enemy Fire Rate', '5', 'Fast,Slow', None),
    ('Rotation', '2', 'Fast,Slow', None), ('ERG', '3', 'Hard,Easy', None), ('Game Mode', '7', 'Arcade,Contest', None)])
GLOB = ('00', [COIN, LIVES, ('Difficulty', '1,5', LEVEL8, '0,1,16,17,2,3,18,19'),
    ('Bonus Life', '3', '10000 + Difficulty x 10000,90000 + Difficulty x 10000', None), DEMO8])
IGMO = ('00', [COIN, LIVES, ('Bonus Life', '1,5', '20000,40000,60000,80000', '0,1,16,17'),
    ('Difficulty', '2,7', LEVEL8, '0,1,2,3,32,33,34,35')])
CATAPULT = ('00', [COIN, LIVES, ('Difficulty', '1,5', '1,2,3,4', '0,1,16,17'),
    ('Bonus Life', '2,3', '20000,40000,60000,80000', None), DEMO8])
EEEKK = ('0E', [COIN, LIVES, ('Difficulty', '1,5', LEVEL8, '0,1,16,17,2,3,18,19'),
    ('Extra Life Range', '3', '20000-90000,100000-170000', None), DEMO8])
T9000 = ('FF', [('Demo Sounds', '0', 'On,Off', None), ('Free Play', '1', 'On,Off', None),
    ('Cabinet', '6', 'Cocktail,Upright', None), ('Flip Screen', '7', 'On,Off', None)])
T9000 = ('FE', T9000[1])

# Index 1, one byte: bit 0 Tristar 9000, bit 1 The Dealer's buttons, bit 2 no
# up and down, bits 6 and 7 the two fixed bits of port 1 that each game checks
PLAIN, SHORT = 'Button 1,Button 2,Start 1P,Start 2P,Coin,Test,Pause', 'A,B,Start,R,Select,,L'
def b(*names): return ','.join(names) + ',Start 1P,Start 2P,Coin,Test,Pause'
CARDS = ('Hold 1,Hold 2,Hold 3,Hold 4,Hold 5,Cancel,Draw,Stand,Play,Coin,Service,Pause', 'Y,X,L,R,B,L2,A,R2,Start,Select,,')

def eprom8(names, crcs):
    return list(zip(names, crcs.split()))
def u(fmt): return [fmt % n for n in ('10', '09', '08', '07', '06', '05', '04', '11')]
def v(fmt): return [fmt % n for n in ('10', '9', '8', '7', '6', '5', '4', '11')]

GAMES = [
 # title, set, parent, mod, year, maker, dips, (buttons, defaults), sticks, ROMs, PROM or nvram
 ('Megadon', 'megadon', None, 0xC4, 1982, 'Epos Corporation (Photar Industries license)', MEGADON, (b('Fire', 'Button 2'), SHORT), '2-way',
  eprom8([f'27{"16" if n == "11" else "32"}u{n}b.bin' for n in ('10', '09', '08', '07', '06', '05', '04', '11')],
   'af8fbe80 097d1e73 526784da 5b060910 8ac8af6d 052bb603 9b8b7e92 599b8b61'), ('74s288.bin', 'c779ea99')),
 ('Catapult', 'catapult', None, 0xC0, 1982, 'Epos Corporation', CATAPULT, (PLAIN, SHORT), '8-way',
  eprom8(u('co3223.u%s'), '50abcfd2 fd5a9a1c 4bfc36f3 4113bb99 966bb9f5 65f9fb9a 648453bc 08fb8c28'), ('co3223.u66', 'e7de76a7')),
 ('Super Glob', 'suprglob', None, 0x80, 1983, 'Epos Corporation', GLOB, (PLAIN, SHORT), '4-way',
  eprom8(v('u%s'), 'c0141324 58be8128 6d088c16 b2768203 976c8f46 340f5290 173bd589 d45b740d'), ('82s123.u66', 'f4f6ddc5')),
 ('The Glob', 'theglob', 'suprglob', 0x80, 1983, 'Epos Corporation', GLOB, (PLAIN, SHORT), '4-way',
  eprom8(v('globu%s.bin'), '08fdb495 827cd56c d1219966 b1649da7 b3457e67 89d582cd 7ee9fdeb 9e05dee3'), ('82s123.u66', 'f4f6ddc5')),
 ('The Glob (earlier)', 'theglob2', 'suprglob', 0x80, 1983, 'Epos Corporation', GLOB, (PLAIN, SHORT), '4-way',
  eprom8(v('611293.u%s'), '870af7ce a3679782 67499d1a 55e53aac c64ad743 f93c3203 ceea0018 6ac83f9b'), ('82s123.u66', 'f4f6ddc5')),
 ('The Glob (set 3)', 'theglob3', 'suprglob', 0x80, 1983, 'Epos Corporation', GLOB, (PLAIN, SHORT), '4-way',
  eprom8(v('theglob3.u%s'), '969cfaf6 8e6c010a 1c1ca5c8 a54b9d22 5a6f82a9 72f935db 81db53ad 0e2e6359'), ('82s123.u66', 'f4f6ddc5')),
 ('IGMO', 'igmo', None, 0xC0, 1984, 'Epos Corporation', IGMO, (b('Fire', 'Move'), SHORT), '8-way',
  eprom8([f'u{n}_igmo_i05134.u{n}' for n in (10, 9, 8, 7, 6, 5, 4, 11)], 'a9f691a4 3c133c97 5692f8d8 630ae2ed d3f20e1d e26bb391 762a4417 8c675837'),
  ('82s123.u66', '1ba03ffe')),
 ('Eeekk!', 'eeekk', None, 0x00, 1983, 'Epos Corporation', EEEKK, (PLAIN, SHORT), '4-way',
  eprom8([f'u{n}_e12063.u{n}' for n in (10, 9, 8, 7, 6, 5, 4, 11)], 'edd05de2 6f57114a bcb0ebbd a0df8f77 61953b0a 4c22c6d9 3d341208 417faff0'),
  ('74s288.u66', 'f2078c38')),
 ('The Dealer', 'dealer', None, 0x03, 1984, 'Epos Corporation', T9000, CARDS, None,
  eprom8([f'u{n}.bin' for n in range(1, 5)], 'e06f3563 726bbbd6 ab721455 ddb903e4'), ('dealer.nv', 'a6f88459')),
 ("Revenger '84 (newer)", 'revngr84', None, 0x01, 1984, 'Epos Corporation', T9000, (PLAIN, SHORT), '4-way',
  eprom8([f'u_{n}__revenger__r06254__=c=_epos_corp.m5l2764k.u{n}' for n in range(1, 5)], '308f231f e80bbfb4 d9270929 d6e6cfa8'),
  ('revngr84.nv', 'a4417770')),
 ("Revenger '84 (older)", 'revenger', 'revngr84', 0x01, 1984, 'Epos Corporation', T9000, (PLAIN, SHORT), '4-way',
  eprom8([f'r06124.u{n}' for n in range(1, 5)], 'fad1a2a5 a8e0ee7b cca414a5 0b81c303'), ('revngr84.nv', 'a4417770')),
 ('Beastie Feastie', 'beastf', 'suprglob', 0x01, 1984, 'Epos Corporation', T9000, (PLAIN, SHORT), '4-way',
  eprom8([f'u_{n}__beastie__feastie__b09084.m5l2764k.u{n}' for n in range(1, 5)], '820d4019 967405d8 3edb5381 c8cd9640'), ('beastf.nv', '98017b09')),
]
BAD = {'catapult', 'revenger'}      # no good copy of the ROMs is known

def mra(title, name, parent, mod, year, maker, dips, buttons, stick, roms, last):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    t9 = mod & 1
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>']
    if name in BAD: x.append('\t<!-- The only known ROM dump is damaged, so this game does not run properly. -->')
    x += [f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>epostristar</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<players>2 (alternating)</players>']
    if stick: x.append(f'\t<joystick>{stick}</joystick>')
    x += [f'\t<buttons names="{e(buttons[0])}" default="{buttons[1]}"></buttons>', '', f'\t<switches default="{dips[0]}" base="0">']
    for n, bits, ids, vals in dips[1]:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{e(n)}" crc="{c}"/>' for n, c in roms]
    if not t9: x += ['\t\t<part repeat="0x800">FF</part>', f'\t\t<part name="{last[0]}" crc="{last[1]}"/>']
    x += ['\t</rom>']
    if t9: x += [f'\t<rom index="4" zip="{zips}" md5="none"><part name="{last[0]}" crc="{last[1]}"/></rom>', '\t<nvram index="4" size="4096"/>']
    return '\n'.join(x + ['</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
