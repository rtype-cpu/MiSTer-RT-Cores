#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

DIPS = [
 ('Lives', '0,2', '1,2,3,4,5,5 (2),5 (3),Infinite'),
 ('Bonus Life', '3,4', '10000,20000,30000,40000'),
 ('Difficulty (no effect)', '5,6', 'Easy,Medium,Hard,Hardest'),
 ('Cabinet', '7', 'Upright,Cocktail'),
 ('Coinage', '9,11', '1 Coin/1 Credit,2 Coins/1 Credit,1 Coin/2 Credits,3 Coins/1 Credit,1 Coin/3 Credits,4 Coins/1 Credit,1 Coin/4 Credits,5 Coins/1 Credit'),
]
ROMS = [('fcombat2.t9', '30cb0c14'), ('fcombat3.10t', 'e8511da0'), ('fcombat1.t5', 'a0cc1216'), ('fcombat6.f3', '97282729'),
 ('fcombat8.d10', 'e810941e'), ('fcombat9.d11', 'f95988e6'), ('fcomba10.d12', '908f154c'), ('fcombat5.l3', '96194ca7'),
 ('fcombat4.p3', 'efe098ab'), ('fcombat7.l11', '401061b5'), ('fcprom_d.k12', '9a348250'), ('fcprom_c.a9', '768ac120'),
 ('fcprom_b.c4', 'ac9049f6'), ('fcprom_a.c2', '7ac480f0')]
BUTTONS = ('Fire,Army,Start 1P,Start 2P,Coin,Pause', 'A,B,Start,R,Select,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Field Combat</name>', '\t<setname>fcombat</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>fieldcombat</rbf>', '\t<year>1985</year>', '\t<manufacturer>Jaleco</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>2</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="02,F0" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="fcombat.zip" md5="none">']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Field Combat.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
