#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

DIPS = [
 ('Lives', '0,1', '2,3,4,Infinite'),
 ('Bonus Life', '2,3', '10000,20000,30000,40000'),
 ('Coinage', '4,5', '1 Coin/1 Credit,1 Coin/2 Credits,2 Coins/1 Credit,3 Coins/1 Credit'),
 ('Flip Screen', '6', 'Off,On'),
 ('Cabinet', '7', 'Cocktail,Upright'),
]
ROMS = [('a1h.bin', '46507488'), ('a2h.bin', '0417653e'), ('a3h.bin', '95485e56'), ('j4.bin', '843783df'),
 ('13b.bin', '3b0e0f7c'), ('15b.bin', '5ccfd782'), ('8b.bin', '6ac6bd98'), ('10b.bin', 'cada7682'), ('a6.bin', 'c721220b')]
BUTTONS = ('Fire,Bomb,Start 1P,Start 2P,Coin,Pause', 'A,B,Start,R,Select,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Sky Army</name>', '\t<setname>skyarmy</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>skyarmy</rbf>', '\t<year>1982</year>', '\t<manufacturer>Shoei</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>2</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="81" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="skyarmy.zip" md5="none">']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Sky Army.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
