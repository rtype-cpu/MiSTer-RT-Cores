#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases'); os.makedirs(OUT, exist_ok=True)
COIN = ['Free Play', '1c/1cr', '2c/1cr', '1c/2cr', '3c/1cr', '2c/3cr', '4c/5cr', '1c/3cr', '1c/5cr', '1c/6cr', '1c/3cr (2)', '1c/5cr (2)', '1c/6cr (2)', '1c/1cr (2)', '1c/2cr (2)', '1c/4cr']
DIPS = [('Coinage', '4,7', ','.join(COIN)), ('Lives', '8,9', '3,4,5,6'),
        ('First Extra Sub', '2,3', '20000,30000,40000,50000'), ('Next Extra Sub', '0,1', '+40000,+50000,+60000,+70000'),
        ('Flip Screen', '12', 'On,Off'),
        ('Cabinet', '13', 'Cocktail,Upright'), ('Demo Sounds', '14', 'Off,On'),
        ('Unused 2-3', '10', 'On,Off'), ('Unused 2-4', '11', 'On,Off'), ('Unused 2-8', '15', 'On,Off')]
ROMS = [('temp 1 pos b6 27128.bin', '6875b31d'), ('temp 2 pos c6 27128.bin', 'bc7f8f43'), ('temp 3 pos d6 2764.bin', '3546c226'),
        ('m sound pos f14 2764.bin', '61536a97'),
        ('vram 1 pos f12 27128  version3.bin', '8d176ba0'), ('vram 2 pos f14 27128  version3.bin', '0677cf3a'), ('vram 3 pos f15 27128  version3.bin', '9a4cd1a0'),
        ('obj 1 pos h1 27128  version3.bin', '63173e65'), ('obj 2 pos h3 27128  version3.bin', '3898d1a8'), ('obj 3 pos h4 27128  version3.bin', '304e2145'),
        ('prom pos a11 n82s129', '339afa95'), ('prom pos a10 n82s129', '3c834094'), ('prom pos a9 n82s129', '8df9cefe'),
        ('prom pos e5 n82s131', '0024b5dd'), ('prom pos c7 n82s129', '9072d259'), ('prom pos c7 n82s129', '9072d259'),
        ('prom pos e4 n82s131', '307aa2cf'), ('prom pos c8 n82s129', '351e1ef8'), ('prom pos c8 n82s129', '351e1ef8')]
x = ['<misterromdescription>', '\t<name>Submarine (Sigma)</name>', '\t<setname>sub</setname>', '\t<mameversion>0276</mameversion>',
     '\t<rbf>submarine</rbf>', '\t<year>1985</year>', '\t<manufacturer>Sigma Enterprises Inc.</manufacturer>', '\t<category>Shooter</category>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>', '\t<players>2 (alternating)</players>',
     '\t<joystick>8-way</joystick>', '\t<num_buttons>2</num_buttons>',
     '\t<buttons names="Torpedo,Bomb,Start 1P,Start 2P,Coin,Coin 2,Pause" default="A,B,Start,R,Select,L,X"></buttons>', '',
     '\t<switches default="1F,FC" base="0">']
x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="sub.zip" md5="none">'] + [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in ROMS] + ['\t</rom>', '</misterromdescription>', '']
open(os.path.join(OUT, 'Submarine (Sigma).mra'), 'w', newline='\n').write('\n'.join(x))
