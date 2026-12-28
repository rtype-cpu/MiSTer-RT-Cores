#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# bit, name, settings from switch value 0 upwards
DIPS = [
 ('0,1', 'Lives', '6,5,4,3'),
 ('2', 'Bonus Life', '500k only,Every 200k'),
 ('3', 'Demo Sounds', 'On,Off'),
 ('4', 'Cabinet', 'Upright,Cocktail'),
 ('5', 'Flip Screen', 'On,Off'),
 ('6', 'Service Mode', 'On,Off'),
 ('8,9', 'Coin A', 'Free Play,2 Coins/1 Credit,1 Coin/2 Credits,1 Coin/1 Credit'),
 ('10,11', 'Coin B', '3 Coins/1 Credit,2 Coins/3 Credits,1 Coin/6 Credits,1 Coin/3 Credits'),
 ('12,13', 'Difficulty', 'Invincibility,Hard,Normal,Easy'),
 ('14,15', 'Starting Area', '4,3,2,1'),
]
ROMS = [('1.2b', 'bc8e4557'), ('2.4b', 'fb73d684'), ('3.5b', 'b14b6ab8'), ('11.15b', '576183ea'), ('10.ic2', '1a5d2bb1'),
        ('7.8g', 'e79ea66f'), ('9.8e', 'b9f64c6f'), ('4.15c', '84d29e76'), ('5.16c', 'f7bb8d82'), ('10.15g', '17874300'),
        ('6.3g', '6ff88615'), ('8.3e', '29f6eb44'), ('clr.13d', 'c4cf0bdd'), ('clr.14d', '5b3b8a9b'), ('clr.15d', '6c072a64'),
        ('clr.19d', '19b66ac6'), ('2e', 'd9c45126')]
BUTTONS = ('Button 1,Button 2,Start 1P,Start 2P,Coin 1,Pause,Coin 2,Service Coin,Test', 'A,B,Start,R,Select,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Mighty Guy</name>', '\t<setname>mightguy</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>mightyguy</rbf>', '\t<year>1986</year>', '\t<manufacturer>Nichibutsu</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>2</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="E7,FF" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for b, n, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="mightguy.zip" md5="none">']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Mighty Guy.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
