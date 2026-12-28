#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# (name, bits, values). Bits 0-7 are SW1, 8-15 SW2. The names follow the switch
# list that the game shows when it starts.
DIPS = [
 ('Coin A', '0,1', '1C 1C,3C 1C,2C 1C,1C 2C'),
 ('Coin B', '2,3', '1C 3C,1C 5C,1C 4C,1C 6C'),
 ('Lives', '4,5', '2,4,3,5'),
 ('Bonus Life', '6,7', '20000,40000,30000,50000'),
 ('Demo Sounds', '8', 'Off,On'),
 ('Continue', '9', 'Off,On'),
 ('Free Play', '10', 'Off,On'),
 ('Invincibility (cheat)', '11', 'Off,On'),
 ('Flip Screen', '12', 'Off,On'),
 ('Cabinet', '13', 'Table,Upright'),
 ('Round Repeat (test)', '14', 'Off,On'),
 ('Freeze (test)', '15', 'Off,On'),
]
ROMS = [('p1', '56881b70'), ('p2', 'a054d9d2'), ('p3', '6201928a'), 0x2000,       # numbers are bytes of padding
        ('p0', 'ef5f7c5b'), 0x1000, ('p4', '86203349'), ('p5', 'a21ac194'), ('p6', 'd99fa790'),
        ('p.m3', '713217aa'), ('p.m4', '384de5c1')]

def mra():
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', '\t<name>Popper</name>', '\t<setname>popper</setname>', '\t<parent>popper</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>popper</rbf>', '\t<year>1983</year>', '\t<manufacturer>Omori Electric</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>',
         '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>',
         '\t<buttons names="Kick,Start 1P,Start 2P,Coin,Service,Pause" default="A,Start,R,Select,,L"></buttons>', '',
         '\t<switches default="24,21" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
    x += ['\t</switches>', '', '\t<rom index="0" zip="popper.zip" md5="none">']
    x += [f'\t\t<part repeat="0x{r:X}">00</part>' if isinstance(r, int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in ROMS]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, 'Popper.mra'), 'w').write(mra())
