#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# bit, name, settings from switch value 0 upwards
COIN = '2 Coins/1 Credit,1 Coin/3 Credits,1 Coin/2 Credits,1 Coin/1 Credit'
DIPS = [
 ('0,1', 'Coin A', COIN),
 ('2,3', 'Coin B', COIN),
 ('4', 'Service Mode', 'On,Off'),
 ('5', 'Next Course', 'In Order,Player Chooses'),
 ('6', 'Race Time', 'Shorter,Longer'),
 ('7', 'Rivals', 'More,Fewer'),
]
ROMS = [('by02', 'b6fdd7fd'), ('by01', '932423a5'), ('by12', '278e7fed'), ('by11', '00624e34'), ('by10', '9227a9ce'), ('by00', '740e4896'),
        ('by09', '273eddae'), ('by07', '8321e332'), ('by08', 'a24bcfef'), ('by05', '592481a7'), ('by06', '9366e9d5'), ('by03', 'd9537d33'), ('by04', '4f4e9d6f'),
        ('by13', 'd38e94fd'), ('by15', 'b0c9de83'), ('by17', '8aff285f'), ('by19', '7eff6d02'), ('by14', '4db6c146'), ('by16', 'adede1e6'), ('by18', '1e9ce047'),
        ('by20', 'e2198c9e'), ('by23.j6', '08dfd511'), ('by22.j5', '8676ad80'), ('by21.j4', '10e2cab4')]
BUTTONS = ('Full Throttle,Half Throttle,Jump,Start,Coin,Coin 2,Service,Pause', 'A,B,X,Start,Select,R,Y,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Counter Steer (Japan)</name>', '\t<setname>cntsteer</setname>',
     '\t<!-- This game is marked "not working" in MAME. What the core had to guess is in its README. -->',
     '\t<mameversion>0289</mameversion>', '\t<rbf>cntsteer</rbf>', '\t<year>1985</year>', '\t<manufacturer>Data East Corporation</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>1</players>', '\t<joystick>2-way, analog</joystick>', '\t<special_controls>handlebar with throttle</special_controls>', '\t<num_buttons>3</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="FF" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for b, n, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="cntsteer.zip" md5="none">']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Counter Steer (Japan).mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
