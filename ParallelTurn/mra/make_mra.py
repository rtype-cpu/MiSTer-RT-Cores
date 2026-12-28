#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COINS = '1C 1C,1C 2C,1C 3C,1C 6C,2C 1C,2C 3C,3C 1C,6C 1C'
DIPS = [
 ('Lives', '0,1', '3,5,7,Infinite (cheat)'),
 ('Bonus Life', '2,3', 'None,20000,50000,100000'),
 ('Cabinet', '6', 'Upright,Cocktail'),
 ('Coin A', '8,10', COINS),
 ('Coin B', '11,13', COINS),
 ('Freeze', '14', 'Off,On'),
 ('Language', '15', 'English,Japanese'),
]
# numbers are bytes of padding
ROMS = [('prom4.8d', 'd3ae0840'), ('prom6.8b', '65f09c56'), ('prom5.7d', 'de48afb4'), ('prom7.7b', 'bfaeff9f'),
 ('prom9.5n', '8b4d944e'),
 ('prom1.8k', '10aba36d'), ('prom2.7k', 'b8a4d94e'), ('prom3.6k', '9f51185b'),
 ('prom11.16f', '129122c6'), ('prom12.16h', '69b09323'), ('prom13.16k', 'e9f67599'),
 ('prom_red.3p', '505fd8c2'), ('prom_grn.4p', '6a00199d'), ('prom_blu.4r', '7b4c5788'), 0xD00,
 ('prom10.16d', 'a96e3c95'), ('prom14.16l', 'ffaa0b8a'), ('prom15.16m', '41445155'), ('prom16.16p', '94814c5d')]
BUTTONS = ('Run 1,Jump,Run 2,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause', 'A,B,X,Start,R,Select,,,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Parallel Turn</name>', '\t<setname>pturn</setname>', '\t<parent>pturn</parent>',
     '\t<mameversion>0289</mameversion>', '\t<rbf>parallelturn</rbf>', '\t<year>1984</year>', '\t<manufacturer>Jaleco</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>',
     '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="09,00" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="pturn.zip" md5="none">']
x += [f'\t\t<part repeat="0x{r:X}">00</part>' if isinstance(r, int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Parallel Turn.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
