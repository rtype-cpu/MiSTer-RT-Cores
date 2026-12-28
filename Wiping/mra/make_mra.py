#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
e = lambda s: escape(str(s), {'"': '&quot;'})

WCOINS = [('Coin B', '0,2', '1C 1C,1C 2C,1C 3C,1C 4C,1C 5C,1C 6C,1C 7C', '1,2,3,4,5,6,7'),
          ('Coin A', '3,5', '1C 1C,2C 1C,3C 1C,4C 1C,5C 1C,6C 1C,7C 1C,Free Play', '1,2,3,4,5,6,7,0'),
          ('Lives', '6,7', '2,3,4,5', None), ('Cabinet', '13', 'Cocktail,Upright', None), ('Test Mode', '14', 'Off,On', None)]
WIPING = ('49,20', WCOINS + [('Bonus Life', '15', '30000 70000,50000 150000', None)])
RUGRATS = ('49,20', WCOINS + [('Bonus Life', '15', '100000 200000,150000 300000', None)])
SHETTLE = ('00,04', [('Coinage', '8,9', '1C 1C,1C 2C,2C 1C,2C 2C', None), ('Cabinet', '10', 'Cocktail,Upright', None),
    ('Lives', '12', '3,5', None), ('Infinite Lives (Cheat)', '7', 'Off,On', None)])
FIRE = ('83,F3', [('Lives', '0,6', '1,2,3,4,5,6,7,255', '0,1,3,7,15,31,63,127'), ('Coinage', '8,9', '3C 1C,2C 1C,1C 2C,1C 1C', None),
    ('Cabinet', '10', 'Upright,Cocktail', None), ('Demo Sounds', '11', 'On,Off', None), ('Bonus Life', '12', '20K 30K+,10K 30K+', None)])

def pad(n, v='00'): return f'\t\t<part repeat="0x{n:X}">{v}</part>'
def rom(n, c): return f'\t\t<part name="{n}" crc="{c}"/>'

def wiping(r):
    """main x3, sound, characters, sprites, palette, two lookups, samples x2, levels x2"""
    snd = [rom(*r[3])] + ([pad(0x1000)] if r[3][0] == '4' else [])
    return [rom(*x) for x in r[:3]] + [pad(0x2000)] + snd + [rom(*r[4]), pad(0x1000), rom(*r[9]), rom(*r[10]),
        rom(*r[5]), pad(0x6000), pad(0x8000), rom(*r[6]), pad(0x2e0), rom(*r[7]), rom(*r[8]), pad(0x500), rom(*r[11]), rom(*r[12])]

GAMES = [
 ('Wiping', 'wiping', None, 0, 1982, 'Nichibutsu', WIPING, ('Fire,-', 'A'), '4-way', wiping([
   ('1', 'b55d0d19'), ('2', 'b1f96e47'), ('3', 'c67bab5a'), ('4', 'a1547e18'), ('8', '601160f6'), ('7', '2c2cc054'),
   ('wip-g13.bin', 'b858b897'), ('wip-f4.bin', '3f56c8d5'), ('wip-e11.bin', 'e7400715'), ('rugr5c8', '67bafbbf'), ('rugr6c9', 'cac84a87'),
   ('wip-e8.bin', 'bd2c080b'), ('wip-e9.bin', '4017a2a6')])),
 ('Rug Rats', 'rugrats', 'wiping', 0, 1983, 'Nichibutsu', RUGRATS, ('Fire,-', 'A'), '4-way', wiping([
   ('1.1d', 'e7e1bd6d'), ('2.2d', '5f47b9ad'), ('3.3d', '3d748d1a'), ('4.3b', 'd4a92c38'), ('8.2d', 'a3dcaca5'), ('7.13c', 'fe1191dd'),
   ('g13.13g', 'f21238f0'), ('eiif4.4f', 'cfc90f3d'), ('eiif4.11e', 'cfc90f3d'), ('5.8c', '67bafbbf'), ('6.9c', 'cac84a87'),
   ('e8.8e', 'bd2c080b'), ('e9.9e', '4017a2a6')])),
 ('Alone Shettle Crew', 'shettle', None, 1, 1984, 'New Digimatic', SHETTLE, ('Fire,-', 'A'), '4-way',
   [rom('1.bin', 'e2b25df4'), rom('2.bin', 'a24bf4ad'), rom('3.bin', 'b88e8213'), pad(0x2000), rom('d.bin', '1e2e7365'), rom('0.5d', 'fa6261da'), pad(0x1000),
    rom('4.bin', 'c9da4245'), rom('4.bin', 'c9da4245'), rom('e.bin', 'a3cef381'), pad(0x6000), pad(0x8000), rom('prom-4.2f', 'befab139'), pad(0x2e0),
    rom('prom-6.4h', '1abbc864'), rom('prom-5.3r', '0f64edb9'), pad(0x500), rom('prom-2.bin', 'bd2c080b'), rom('prom-3.bin', '4017a2a6')]),
 ('Fire Battle', 'firebatl', None, 2, 1984, 'Wood Place (Taito license)', FIRE, ('Fire,Bomb', 'A,B'), '8-way',
   [rom('rom01.e8', '10e24ef6'), rom('rom02.d8', '47f79bee'), rom('rom03.c8', '693459b9'),
    '\t\t<!-- The board has a chip here (Z4) that was never read out. The game checks this one value. -->', pad(0x124), '\t\t<part>02</part>', pad(0x1edb),
    rom('rom04.r6', '5f232d9a'), rom('rom15.m4', '8b5464d6'), pad(0x1000), rom('rom05.f3', '21544cd6'), rom('rom05.f3', '21544cd6'),
    rom('rom14.f4', '36a508a7'), rom('rom13.h4', 'a2ec508e'), rom('rom12.j4', 'f80ece92'), rom('rom11.k4', 'b293e701'),
    rom('rom09.n4', '77ea3e39'), rom('rom08.p4', '1b7585dd'), rom('rom07.s4', 'e3ec9825'), rom('rom06.u4', 'd29fab5f'),
    rom('prom6.h1', 'b117d22c'), rom('prom7.f1', '9b6b4f56'), rom('prom8.e1', '67cb68ae'), rom('prom9.p2', 'dd015b80'), rom('prom10.n2', '71b768c7'),
    rom('prom4.s1', '06523b81'), rom('prom5.p1', '75ea8f70'), rom('prom11.m2', 'ba42a582'), rom('prom12.h2', 'f2540c51'), rom('prom13.w8', '4e2a2781'),
    rom('prom3.j4', 'bd2c080b'), rom('prom2.k2', '4017a2a6')]),
]

def mra(title, name, parent, mod, year, maker, dips, buttons, stick, parts):
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>wiping</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>', f'\t<joystick>{stick}</joystick>',
         f'\t<buttons names="{buttons[0]},Start 1P,Start 2P,Coin,Pause{",Coin 2" if mod == 0 else ""}" default="{buttons[1]},Start,R,Select,L{",X" if mod == 0 else ""}"></buttons>', '',
         f'\t<switches default="{dips[0]}" base="0">']
    for n, bits, ids, vals in dips[1]:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    return '\n'.join(x + ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">'] + parts
        + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
