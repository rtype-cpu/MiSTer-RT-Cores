#!/usr/bin/env python3
"""Writes the .mra files into ../releases. The ROM tables are in roms.py.

ROM image: 00000 main program, 04000 second program, 08000 sound program, 0A000 characters and sprites,
0C000 left, 0E000 right and 10000 centre tiles, 12000 rain, 12800 headlamp, 13000 car, 14000 PROMs."""
import os
from xml.sax.saxutils import escape
from roms import ROMS
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
COIN = ','.join([f'1 Coin/{n} Play{"s" * (n > 1)}' for n in range(1, 9)] + [f'{n} Coins/1 Play' for n in range(2, 10)])
# From the manual, page 3 and 4, and the program. MAME has 5th/6th and 1 way/2 way the other way round.
DIPS = [('Coin A', '0,3', COIN), ('Coin B', '4,7', COIN), ('Extra Race', '8,9', '4th,5th,6th,7th'), ('Coin B (leave Off)', '10', 'On,Off'),
        ('RAM Test', '11', 'Off,On'), ('Coin System', '12', '1 Way,2 Way'), ('Display 1981', '13', 'Yes,No'),
        ('Score on Screen', '14', 'Off,On'), ('No Crashes (not in manual)', '15', 'Off,On')]
GAMES = [('Grand Champion (set 1)', 'grchamp', None), ('Grand Champion (set 2)', 'grchampa', 'grchamp'), ('Grand Champion (set 3)', 'grchampb', 'grchamp')]

def mra(title, name, parent):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>grandchampion</rbf>', '\t<year>1981</year>', '\t<manufacturer>Taito</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<players>1</players>', '\t<joystick>wheel, pedal</joystick>',
         '\t<buttons names="Gas,Shift,Coin,Coin B,Service,Pause" default="A,B,Select,R,X,L"></buttons>', '', '\t<switches default="00,55" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    at = 0
    for a, size, f, crc in ROMS[name]:
        assert a == at, (name, f); at += size
        x.append(f'\t\t<part name="{f}" crc="{crc}"/>')
    assert at == 0x14040
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w', newline='\n').write(mra(*g))
    print(len(GAMES), 'files')