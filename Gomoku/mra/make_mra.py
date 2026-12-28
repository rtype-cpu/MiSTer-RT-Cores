#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

DIPS = [
 ('Service Mode', '0', 'Off,On'),
 ('Lives', '1,2', '2,4,3,5'),
 ('Time', '3', '60,80'),
 ('Coin 1', '4,5', '1 Coin/1 Credit,3 Coins/1 Credit,2 Coins/1 Credit,Free Play'),
 ('Coin 2 and Service', '6,7', '1 Coin/1 Credit,1 Coin/3 Credits,1 Coin/2 Credits,1 Coin/4 Credits'),
 ('Cabinet', '12', 'Cocktail,Upright'),
]
ROMS = [('rj_1.7a', 'ed20d539'), ('rj_2.7c', '26a28516'), ('rj_3.7d', 'd05db072'), ('rj_4.7f', '6e3d1c18'), ('rj_5.4e', 'eaf541b4'), None,
 ('rj_6.4r', 'ed26ae36'), ('rj_7.3c', 'd1ed1365'), ('rj_prom.8n', '9ba43222'), ('rj_prom.7p', '5b5464f8'), ('rj_prom.7r', '3004585a'),
 ('rj_prom.1m', '5da2f2bd'), ('rj_prom.1l', 'fe4ef393')]
BUTTONS = ('Place Stone,Start 1P,Start 2P,Coin 1,Coin 2,Service Coin,Pause', 'A,Start,R,Select,X,Y,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Gomoku Narabe Renju</name>', '\t<setname>gomoku</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>gomoku</rbf>', '\t<year>1981</year>', '\t<manufacturer>Nichibutsu</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>1</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="00,10" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="gomoku.zip" md5="none">']
x += [f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' if r else '\t\t<part repeat="0x800">00</part>' for r in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Gomoku Narabe Renju.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
