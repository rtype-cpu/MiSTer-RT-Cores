#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

DIPS = [  # bits, name, choices for 0, 1, 2 ...
 ('0', 'Cabinet', 'Upright,Cocktail'), ('1', 'Service Mode', 'On,Off'), ('2', 'Flip Screen', 'On,Off'),
 ('3,5', 'Coin A', '5C 1C,1C 5C,3C 1C,1C 2C,4C 1C,1C 3C,2C 1C,1C 1C'), ('6,7', 'Coin B', '2C 3C,1C 2C,2C 1C,1C 1C'),
 ('8,9', 'Difficulty', 'D,C,A,B'), ('10,11', 'Bonus Life', '100k 200k 400k,50k 100k 200k,20k 50k 100k,30k 80k 150k'),
 ('12,13', 'Lives', '4,2,1,3'), ('14', 'Level Select', 'On,Off'), ('15', 'Demo Sounds', 'On,Off')]
ROMS = [('1.15j', 'f59b5fa2'), ('3.4h', '36f88e54'), ('2.14j', '21ecc248'), ('t5182.rom', 'd354c8fc'), 0x1E000,
 ('12.7a', '6da5fda9', '10.5a', '3313e74a'), ('13.9a', 'a4f689ec', '11.6a', 'fa6490b8'),
 ('16.11a', '92f2cb49', '14.13a', 'a9cd5225'), ('17.10a', '3fec33f7', '15.12a', 'ce5c4c8b')]     # even, odd bytes

x = ['<misterromdescription>', '\t<name>Metal Freezer (Japan)</name>', '\t<setname>metlfrzr</setname>', '\t<mameversion>0289</mameversion>',
     '\t<rbf>metalfreezer</rbf>', '\t<year>1989</year>', '\t<manufacturer>Seibu Kaihatsu</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>',
     '\t<buttons names="Button 1,Button 2,Start 1P,Start 2P,Coin,Pause,Coin 2" default="A,B,Start,R,Select,L,X"></buttons>', '',
     '\t<switches default="FE,7F" base="0">']
x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for b, n, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="metlfrzr.zip|t5182.zip" md5="none">']
for r in ROMS:
    if isinstance(r, int): x.append(f'\t\t<part repeat="0x{r:X}">00</part>')
    elif len(r) == 2: x.append(f'\t\t<part name="{r[0]}" crc="{r[1]}"/>')
    else: x += ['\t\t<interleave output="16">', f'\t\t\t<part name="{r[0]}" crc="{r[1]}" map="01"/>', f'\t\t\t<part name="{r[2]}" crc="{r[3]}" map="10"/>', '\t\t</interleave>']
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Metal Freezer (Japan).mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
