#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# bits 0-7: DSW1, 8-15: DSW2
DIPS = [
 ('Coin A', '0,1', '1 Coin/1 Credit,2 Coins/1 Credit,1 Coin/3 Credits,4 Coins/3 Credits'),
 ('Coin B', '2,3', '1 Coin/1 Credit,2 Coins/1 Credit,3 Coins/1 Credit,4 Coins/3 Credits'),
 ('Lives', '4', '3,5'),
 ('Bonus Life', '5', 'Every 10000,At 10000 only'),
 ('Night Length', '6', '2 minutes,1 minute'),
 ('Unused 1-8', '7', 'On,Off'),
 ('Cabinet', '8', 'Cocktail,Upright'),
] + [(f'Unused 2-{i - 7}', str(i), 'On,Off') for i in range(9, 15)] + [
 ('Infinite Lives (Cheat)', '15', 'Off,On'),
]
ROMS = [('1h.1h', '7e69ff9b'), ('2h.2h', 'e94155f8'), ('3h.3h', 'ce27dd90'), ('4h.4h', 'a25f00bc'), ('s_9d.9d', 'e13a7aef'),
 ('cg_p1.6e', '042661a4'), ('cg_p2.7e', 'e9dd9dff'), ('tb24s10.16a', 'bc60a2eb'), ('tb24s10.16b', 'aa6b627b')]
BUTTONS = ('Hide,Hide 2,Start 1P,Start 2P,Coin 1,Coin 2,Pause', 'A,B,Start,R,Select,X,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Vampire (prototype?)</name>', '\t<setname>vampire</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>vampire</rbf>', '\t<year>1983</year>', '\t<manufacturer>Entertainment Enterprises, Ltd.</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>1</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="E0,7F" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="vampire.zip" md5="none">']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Vampire (prototype).mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
