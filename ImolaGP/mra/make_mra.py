#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
COINS = ','.join(['1 Coin/1 Credit'] + [f'{n} Coins/1 Credit' for n in range(2, 9)])
COINS2 = ','.join(['1 Coin/1 Credit'] + [f'1 Coin/{n} Credits' for n in range(2, 9)])
# bits 0-7: first switch (4000), 8-15: second switch (5800, in set 2 6000)
DIPS = [
 ('Coin 1', '0,2', COINS),
 ('Extended Play At', '3,4', '1500,2000,2500,3000'),
 ('Test', '5,7', 'Off,Test A (Steering),Test C (Coin 1),Test D (Coin 2),Memory,Colors and Sound,Grid and Displays,Unused'),
 ('Coin 2', '8,10', COINS2),
 ('Next Extended Play', '11,12', '1000 more,1500 more,2000 more,6500 more'),
 ('Time', '13', 'Normal,Short'),
 ('Unused 2-7', '14', 'Off,On'),
 ('Unused 2-8', '15', 'Off,On'),
]
SETS = [
 ('Imola Grand Prix (set 1)', 'imolagp', 0, 'imolagp.zip',
  [('03.bin','a8be1c83'),('01.bin','aa6fc1ea'),('04.bin','c45c459c'),('02.bin','a80e193b'),
   ('12.bin','f9658100'),('08.bin','3a23a90e'),('11.bin','5252e22e'),('07.bin','ce3459ff'),
   ('10.bin','a043ded9'),('06.bin','3ff5997d'),('09.bin','b5eb210e'),('05.bin','f59e426e')]),
 ('Imola Grand Prix (set 2)', 'imolagpo', 1, 'imolagpo.zip|imolagp.zip',
  [('yd.bin','5eb61bb7'),('yc.bin','f7468a3b'),('yb.bin','9f21506e'),('ya.bin','23fbcf14'),
   ('xx.bin','059d6294'),None,('xm.bin','64ebb7de'),None,('xc.bin','397fd1f3'),None,None,('xi.bin','ef54efa2'),
   ('xy.bin','fea8e31e'),('xd.bin','0c601fc9'),('xs.bin','5d15ac52'),('xa.bin','a95f5461'),
   ('xp.bin','4b6d63ef'),('xo.bin','c1d7f67c'),('xr.bin','8a8667aa'),('xe.bin','e0e81120')]),
]
BUTTONS = ('Gas,Shift Gear,Low Gear,High Gear,Coin 1,Coin 2,Pause', 'A,B,X,Y,Select,R,L')
e = lambda s: escape(str(s), {'"': '&quot;'})
os.makedirs(OUT, exist_ok=True)
for name, setname, mod, zips, roms in SETS:
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{setname}</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>imolagp</rbf>', '\t<year>1981</year>', '\t<manufacturer>RB Bologna</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>1</players>', '\t<special_controls>steering wheel, pedal, gear lever</special_controls>', '\t<num_buttons>4</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="00,00" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' if r else '\t\t<part repeat="1024">FF</part>' for r in roms]
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
