#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

DIPS = [
 ('Lives', '0,1', '2,3,4,5'),
 ('Cabinet', '2', 'Cocktail,Upright'),
 ('Disable Collision (buggy)', '3', 'Off,On'),
 ('Show Copyright Date', '4', 'On,Off'),
 ('Unknown 6', '5', 'On,Off'),
 ('Unknown 7', '6', 'On,Off'),
 ('Unknown 8', '7', 'On,Off'),
]
ROMS = [('de07.1h.2716', 'fa9c93a3'), ('de08.3h.2716', 'bdff3e77'), ('de09.4h.2716', 'eed05875'),
 ('de10.5h.2716', '71301be6'), ('de11.6h.2716', 'd241db51'), ('de12.7h.2716', '208e3e9a'),
 ('de18.ic1.2716', '182a5c24'), ('de04.ic9.2716', '098269ac'), ('de05.ic14.2716', '878f68b2'), ('de06.ic19.2716', '0b1ead90'),
 ('de01.11c.2716', 'bf770730'), ('de02.5b.82s137', 'fe4b278c'), ('de15.3a.82s137', 'c2816161')]
BUTTONS = ('Fire,Start 1P,Start 2P,Coin,Tilt,Pause', 'A,Start,R,Select,,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Space Cyclone (Japan)</name>', '\t<setname>scyclone</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>spacecyclone</rbf>', '\t<year>1980</year>', '\t<manufacturer>Taito Corporation</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>2-way horizontal</joystick>', '\t<num_buttons>1</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="E5" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="scyclone.zip" md5="none">']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Space Cyclone (Japan).mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
