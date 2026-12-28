#!/usr/bin/env python3
"""Writes the .mra file into ../releases."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
# bit, name, texts, values. The meaning of bits 4 to 6 is from the program (22BB-2312).
DIPS = [('0', 'Demo Sounds', 'On,Off', None), ('1', 'Coinage', '1c/1cr,1c/2cr', '1,0'), ('2', 'Drop Target', 'On,Off', '1,0'),
        ('3', 'Cabinet', 'Upright,Cocktail', None), ('5', 'First Bonus', '150000,200000', '1,0'),
        ('4', 'Next Bonus every', '70000,100000', '1,0'), ('6', 'Bonus gives', 'Ball,Credit', '1,0'), ('7', 'Balls', '3,5', '1,0')]
ROMS = [('3.d5', '123bd992'), ('1.l5', '4632263b'), ('2.m5', 'e2bdce13'), ('4.f5', 'd27e0184'), ('s.s5', '34515a7b'), ('cg.l6', '8d87f6b9'),
        ('b.h6', 'bbc8fdcc'), ('r.f6', '8c02fe71'), ('g.d6', '8624d07f'), ('m3-7611-5.f8', 'f0248102')]
x = '''<misterromdescription>
	<name>Flipper Jack</name>
	<setname>flipjack</setname>
	<!-- Added, not on the board: Flip Screen, Pause, and stick down = Shoot, stick up = Shake.
	     The core's menu has "Stick = Shoot and Shake"; Off leaves the four buttons of the board. -->
	<mameversion>0289</mameversion>
	<rbf>flipperjack</rbf>
	<year>1983</year>
	<manufacturer>Jackson Co., Ltd.</manufacturer>
	<resolution>15kHz</resolution>
	<rotation>vertical (ccw)</rotation>
	<players>2 (alternating)</players>
	<buttons names="Left Flipper,Right Flipper,Shoot,Shake,Start 1P,Start 2P,Coin,Pause" default="A,B,X,Y,Start,R,Select"></buttons>

	<switches default="F6" base="0">
'''
for b, n, t, v in DIPS: x += f'\t\t<dip bits="{b}" name="{n}" ids="{t}"' + (f' values="{v}"' if v else '') + '/>\n'
x += '\t</switches>\n\n\t<rom index="0" zip="flipjack.zip" md5="none">\n'
for n, c in ROMS: x += f'\t\t<part name="{n}" crc="{c}"/>\n'
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Flipper Jack.mra'), 'w', newline='\n').write(x + '\t</rom>\n</misterromdescription>\n')
