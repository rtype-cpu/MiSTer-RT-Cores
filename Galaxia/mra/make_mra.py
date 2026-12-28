#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file (from MAME zaccaria/galaxia.cpp)."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

GAL = [('galaxia.8h', 'f3b4ffde'), ('galaxia.10h', '6d07fdd4'), ('galaxia.11h', '1520eb3d'), ('galaxia.13h', '1d22219b'), ('galaxia.8i', '45b88599'),
       ('galaxia.10i', '76bd9fe3'), ('galaxia.11i', '4456808a'), ('galaxia.13i', 'cf653b9a'), ('galaxia.11l', '50c6a645'), ('galaxia.13l', '3a9c38c7'),
       ('galaxia.3d', '1dc30185'), ('galaxia.1d', '2dd50aab'), ('prom.11o', 'ae816417')]
def but(new): return [(n, new.get(n, c)) for n, c in GAL]
AST = [('astro.8h', 'b0ec246c'), ('astro.10h', '090d360f'), ('astro.11h', '72ab1378'), ('astro.13h', '2dc4c895'), ('astro.8i', 'ab87fbfc'),
       ('astro.10i', '533675c1'), ('astro.11i', '59cf8901'), ('astro.13i', '8d1575e0'), ('astro.11l', '29f52f57'), ('astro.13l', '882cdb87'),
       ('astro.1d', '6053f834'), ('astro.3d', '822505aa')]
ASA = [('3.8h', '73d45b59'), ('4.10h', '01c471cf'), ('5.11h', '2ce443b1'), ('6.13h', 'e085c293'), ('7.8i', '80078a6c'),
       ('8.10i', '9535d0a9'), ('9.11i', 'f3bea168'), ('10.13i', 'c2a07996'), ('11.11l', 'b59423cb'), ('12.13l', 'be0356c2'),
       ('1.1d', 'c63187ed'), ('2.3d', 'd301503d')]

def dips(bonus):
    return [('Coin A', '0,1', '1 Coin 1 Credit,1 Coin 2 Credits,1 Coin 3 Credits,1 Coin 5 Credits'),
            ('Coin B', '2', '2 Coins 1 Credit,1 Coin 1 Credit'), ('Lives', '3', '3,5'),
            ('Difficulty', '4,5', 'Easy,Medium,Medium 2,Hard'),
            ('High Score', '8', 'Normal,Random'), ('Random High Score', '9,10', 'Low,Medium,Medium-High,High'),
            ('Bonus Life', '11,12', 'None,' + bonus), ('Switch 2N:2 (unknown)', '13', 'On,Off')]

GAMES = [
 # title, set, parent, year, board (bit 0 Astro Wars, bit 1 input port of set 2), bonus lives, ROMs
 ('Galaxia (set 1)', 'galaxia', None, 1979, 0, '2500,3500,5500', GAL),
 ('Galaxia (set 2)', 'galaxiaa', 'galaxia', 1979, 2, '2500,3500,5500', but({'galaxia.10i': 'c0baa654'})),
 ('Galaxia (set 3)', 'galaxiab', 'galaxia', 1979, 0, '2500,3500,5500',
  but({'galaxia.11h': '5682d56f', 'galaxia.13h': '80dafe84', 'galaxia.13i': 'ffe86fdb', 'galaxia.11l': '8e3f5343'})),
 ('Astro Wars (set 1)', 'astrowar', None, 1980, 1, '3000,5000,7000', AST),
 ('Astro Wars (set 2)', 'astrowara', 'astrowar', 1980, 1, '3000,5000,7000', ASA),
]

def mra(title, name, parent, year, board, bonus, roms):
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x = ['<misterromdescription>', f'\t<name>{title}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>zaccariagalaxia</rbf>', f'\t<year>{year}</year>', '\t<manufacturer>Zaccaria / Zelco</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>2-way horizontal</joystick>',
         '\t<buttons names="Fire,Start 1P,Start 2P,Coin A,Coin B,Pause" default="A,Start,R,Select,,L"></buttons>', '',
         '\t<switches default="04,10" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in dips(bonus)]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{board:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    for i, (n, c) in enumerate(roms):
        if i == 5: x.append('\t\t<part repeat="0xC00">00</part>')
        if i == 10: x.append('\t\t<part repeat="0xC00">00</part>')
        x.append(f'\t\t<part name="{n}" crc="{c}"/>')
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
