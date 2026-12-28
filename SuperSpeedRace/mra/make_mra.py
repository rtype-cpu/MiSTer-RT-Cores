#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

DIPS = [
 ('Coinage', '0,1', '1 Coin/1 Credit,2 Coins/1 Credit,1 Coin/2 Credits,2 Coins/3 Credits', None),
 ('Game Time', '2,3', '60 seconds,70 seconds,80 seconds,90 seconds', None),
 ('Extended Time', '4', '20 seconds,30 seconds', None),
 ('Service Mode', '5,7', 'Play Mode,RAM/ROM Test,Accelerator Adjustment', '1,5,7'),
]
ROMS = [('ssr0000.pgm', 'bfc7069a'), ('ssr0800.pgm', 'ec46b59a'), ('ssrm762a.f3', 'de4653a9'), ('ssrm762b.j3', 'ef6a1cd6'), ('ssrm762c.l3', 'ebaad3ee')]
BUTTONS = ('Gas,Shift,Low Gear,High Gear,Coin,Tilt,Pause', 'A,B,X,Y,Select,,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Super Speed Race</name>', '\t<setname>sspeedr</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>superspeedrace</rbf>', '\t<year>1979</year>', '\t<manufacturer>Midway (Taito license)</manufacturer>',
     '\t<category>Racing</category>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>1</players>', '\t<joystick>2-way horizontal</joystick>', '\t<special_controls>steering wheel, pedal, shifter</special_controls>', '\t<num_buttons>2</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="28" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"' + (f' values="{v}"' if v else '') + '/>' for n, b, i, v in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="sspeedr.zip" md5="none">']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Super Speed Race.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
