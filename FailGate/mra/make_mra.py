#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
COIN = '5 Coins 1 Credit,4 Coins 1 Credit,3 Coins 1 Credit,2 Coins 1 Credit,1 Coin 4 Credits,1 Coin 3 Credits,1 Coin 2 Credits,1 Coin 1 Credit'
DIPS = [
 ('Coin A', '0,2', COIN), ('Coin B', '3,5', COIN),
 ('Lives', '8', '5,3'),
 ('Starting Energy', '9,10', '2700,1800,2100,2400'),
 ('Energy per Pickup', '11,12', '180,150,90,120'),
 ('Difficulty', '13,14', 'Hardest,Hard,Medium,Easy'),
]
ROMS = [l.split() for l in '''back1.fail.1c de6bb59b
back1.fail.1b 0421b0f7
back0.fail.1b a80066d6
back0.fail.1c 71aae804
obj.fail.1a b32f1357
fail.k19 b8ed4b0d
fail.k20 893132a0
fail.f7 9d74085e
fail.f6 9cb6e402
fail.f11 845047d0
fail.d16 c784cc55
back1.fail.2b 36eead99
back0.fail.2b dbb1709f
obj.fail.2a 5d11f0de'''.splitlines()]
BUTTONS = ('Shock Wave,Thrust,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause', 'A,B,Start,X,Select,R,Y,L')
x = ['<misterromdescription>', '\t<name>Fail Gate</name>', '\t<setname>failgate</setname>', '\t<rbf>FailGate</rbf>',
     '\t<mameversion>0276</mameversion>', '\t<year>1991</year>', '\t<manufacturer>Success</manufacturer>', '\t<category>Shooter</category>',
     '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>', '\t<resolution>15kHz</resolution>',
     '\t<players>2 (simultaneous)</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>2</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"/>', '\t<switches default="FF,FF">']
x += [f'\t\t<dip name="{n}" bits="{b}" ids="{i}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '\t<rom index="0" zip="failgate.zip" md5="none">']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Fail Gate.mra'), 'w', newline='\n').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
