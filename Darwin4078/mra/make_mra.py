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
 ('5', 'Cabinet', 'Upright,Cocktail'),
 ('6', 'Demo Sounds', 'Off,On'),
 ('8', 'Lives', '5,3'),
 ('9', 'Bonus Life', '30k 80k and every 80k,20k 50k and every 50k'),
 ('10,11', 'Difficulty', 'Hardest,Hard,Medium,Easy'),
 ('13', 'Flip Screen', 'On,Off'),
]
ROMS = [('darw_04.rom', '0eabf21c'), ('darw_05.rom', 'e771f864'), ('darw_07.rom', '97ac052c'), ('darw_06.rom', '2a9fb208'),
        ('darw_08.rom', '6b580d58'), ('darw_09.rom', '067b4cf5'), ('darw_03.rom', '57d0350d'), ('darw_02.rom', '559a71ab'),
        ('darw_01.rom', '15a16973'), ('darw_10.rom', '487a014c'), ('darw_11.rom', '548ce2d1'), ('darw_12.rom', 'faba5fef'),
        ('df.12', '89b952ef'), ('df.13', 'd595e91d')]
BUTTONS = ('Button 1,Button 2,Start 1P,Start 2P,Coin,Coin 2,Service,Pause', 'A,B,Start,R,Select,L,X,Y')

e = lambda s: escape(str(s), {'"': '&quot;'})
x = ['<misterromdescription>', '\t<name>Darwin 4078 (Japan)</name>', '\t<setname>darwin</setname>',
     '\t<mameversion>0289</mameversion>', '\t<rbf>darwin4078</rbf>', '\t<year>1986</year>', '\t<manufacturer>Data East Corporation</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>2</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="DF,FF" base="0">']
x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for b, n, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="darwin.zip" md5="none">']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in ROMS]
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Darwin 4078 (Japan).mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
