#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
# DE-0207-0, SW1. A set bit is an open switch
DIPS = [('Coin B', '0,1', '2C/1C,1C/3C,1C/2C,1C/1C'), ('Coin A', '2,3', '2C/1C,1C/3C,1C/2C,1C/1C'), ('Difficulty', '4', 'Hard,Easy'),
    ('Lives', '5', '1,3'), ('Bonus Life', '6', 'None,50k and 70k'), ('Cabinet', '7', 'Upright,Cocktail')]
ROMS = [('cp01.16c', 'a0c3c24c'), ('cp00-2.17c', 'a045e463'), ('cp02.14c', 'c2b66cea'), ('cp12.17h', 'b87b96de'), ('cp14.13h', 'd31db368'), ('cp13.15h', '2dc38c3d'),
    ('cp05.9c', 'df2dc3cb'), ('cp04.10c', 'f7dce87b'), ('cp03.12c', 'dea247fb'), ('cp08.5c', '4cf35192'), ('cp07.6c', '0e3727f2'), ('cp06.7c', '2f337c08'),
    ('cp11.1c', '33e6160a'), ('cp10.2c', 'bfa324c0'), ('cp09.4c', '3f58b647'), ('cp17.4k', 'cf03706e'), ('cp16.5k', '5fedc8ba'), ('cp15.6k', '655936eb')]
x = ['<misterromdescription>', '\t<name>Chanbara (Japan)</name>', '\t<setname>chanbara</setname>', '\t<parent>chanbara</parent>', '\t<mameversion>0289</mameversion>',
     '\t<rbf>chanbara</rbf>', '\t<year>1985</year>', '\t<manufacturer>Data East Corporation</manufacturer>', '\t<resolution>15kHz</resolution>',
     '\t<rotation>vertical (ccw)</rotation>', '\t<players>2 (alternating)</players>', '\t<joystick>2x 4-way</joystick>',
     '\t<buttons names="Sword Up,Sword Down,Sword Left,Sword Right,Start 1P,Start 2P,Coin,Pause,Service" default="X,B,Y,A,Start,R,Select,L"></buttons>', '',
     '\t<switches default="7F" base="0">']
x += [f'\t\t<dip bits="{b}" name="{n}" ids="{escape(i)}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="chanbara.zip" md5="none">'] + [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in ROMS] + ['\t</rom>', '</misterromdescription>', '']
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Chanbara (Japan).mra'), 'w').write('\n'.join(x))
