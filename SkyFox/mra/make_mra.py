#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# bits 0-7 E001, 8-15 E002, 16-23 F001
DIPS = [('Lives', '16,18', '1,2,3,4,5,Infinite', '0,1,2,3,4,7'), ('Bonus Life', '3,4', '20K,30K,40K,50K', None),
    ('Difficulty', '5', 'Hard,Medium', None), ('Flip Screen', '6', 'On,Off', None), ('Cabinet', '7', 'Upright,Cocktail', None),
    ('Coinage', '9,11', '5c/1cr,4c/1cr,3c/1cr,2c/1cr,1c/1cr,1c/2cr,1c/3cr,1c/4cr', '7,5,3,1,0,2,4,6'),
    ('Unknown 1', '0', 'On,Off', None), ('Unknown 2', '1', 'On,Off', None), ('Unknown 3', '2', 'On,Off', None)]
END = [('skyfox10.bin', '19f58f9c')]
PROMS = [('sfoxrprm.bin', '79913c7f'), ('sfoxgprm.bin', 'fb73d434'), ('sfoxbprm.bin', '60d2ab41')]
P2, P4, P6, P8, SND = ('skyfox2.bin', 'e15e0263'), ('skyfox4.bin', '358053bb'), ('skyfox6.bin', 'cc37e15d'), ('skyfox8.bin', '0e3edc49'), ('skyfox9.bin', '0b283bf5')
GAMES = [
 ('Sky Fox', 'skyfox', None, 'Jaleco (Nichibutsu USA license)',
  [('skyfox1.bin', 'b4d4bb6f'), P2, SND] + END + [('skyfox3.bin', '3a17a929'), P4, ('skyfox5.bin', 'c1215a6e'), P6, ('skyfox7.bin', 'fa2ab5b4'), P8] + PROMS),
 ('Exerizer (Japan)', 'exerizer', 'skyfox', 'Jaleco',
  [('1.2v', '5df72a5d'), P2, SND] + END + [('skyfox3.bin', '3a17a929'), P4, ('skyfox5.bin', 'c1215a6e'), P6, ('7.7p', 'c9bbfe5c'), P8] + PROMS),
 ('Exerizer (bootleg)', 'exerizerb', 'skyfox', 'bootleg',
  [('1-a', '5df72a5d'), P2, SND] + END + [('1-c', '450e9381'), P4, ('1-e', '50a38c60'), P6, ('1-g', 'c9bbfe5c'), P8] + PROMS),
]

def mra(title, name, parent, maker, roms):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>skyfox</rbf>', '\t<year>1987</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>',
         '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>',
         '\t<buttons names="Fire,Button 2,Start 1P,Start 2P,Coin 1,Pause,Coin 2" default="A,B,Start,R,Select,L,X"></buttons>', '',
         '\t<switches default="4F,F1,FA" base="0">']
    for n, bits, ids, vals in DIPS:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in roms]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
