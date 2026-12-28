#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

STEPS = '0,1,2,3,-4,-3,-2,-1'
DIPS = [        # bits 0-7 switch set A, 8-15 set B, 16-23 set C
 ('Lives', '4', '3,4'),
 ('Bonus Life', '3', '5000,10000'),
 ('Extra Credit', '20,21', 'None,10000,20000,30000'),
 ('Coinage', '6,7', '1C 1C,2C 1C,1C 2C,Free Play'),
 ('Enemy Tanks', '22,23', 'Up to 1,Up to 2,Up to 3,Up to 4'),
 ('Unknown A3 (timer)', '2', 'Short,Long'),
 ('Cabinet', '5', 'Cocktail,Upright'),
 ('Flip Screen', '16', 'On,Off'),
 ('Flip Player 2 (Cocktail)', '0', 'Off,On'),
 ('Board V Position (8 lines)', '10,12', STEPS),
 ('Board H Position (8 dots)', '13,15', STEPS),
 ('Unknown A2', '1', 'On,Off'),
]
ROMS = [('r2d1.1c', '20606a0f'), ('r2d2.1a', '7561c67f'), ('r2d3.2c', 'fc53c538'), ('r2d4.2a', '56636225'), ('r2d5.7l', 'c49bed15')]
# a name "-" would use up no entry of the default list
BUTTONS = ('Fire,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause', 'A,Start,R,Select,X,Y,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>R2D Tank</name>', '\t<setname>r2dtank</setname>', '\t<parent>r2dtank</parent>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>r2dtank</rbf>', '\t<year>1980</year>', '\t<manufacturer>Sigma Enterprises</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>4-way</joystick>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="2F,00,FF" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="r2dtank.zip" md5="none">']
x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'R2D Tank.mra'), 'w').write('\n'.join(x + ['\t</rom>', '\t<nvram index="4" size="8"/>', '</misterromdescription>', '']))
