#!/usr/bin/env python3
"""Writes the .mra files into ../releases"""
import os
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
SETS = [  # name, setname, year, manufacturer, zip, Z80 fixed, Z80 banks, text
	('The Deep (Japan)', 'thedeep', 1987, 'Woodplace Inc.', 'thedeep.zip', ('dp-10.rom', '7480b7a5'), ('dp-09.rom', 'c630aece'), ('dp-11.rom', '196e23d1')),
	('Run Deep', 'rundeep', 1988, 'Cream Co., Ltd.', 'rundeep.zip|thedeep.zip', ('3', 'c9c9e194'), ('9', '931f4e67'), ('11', '5d29e4b9')),
]
SOUND, MCU = ('dp-12.rom', 'c4e848c4'), ('dp-14', '0b886dad')
COLOURS = [('fi-2', 'f305c8d5'), ('fi-3', 'f61a9686')]
SPRITES = [('dp-08.rom', 'c5624f6b'), ('dp-07.rom', 'c76768c1'), ('dp-06.rom', '98adea78'), ('dp-05.rom', '76ea7dd1')]
PICTURES = [('dp-03.rom', '6bf5d819'), ('dp-01.rom', 'e56be2fe'), ('dp-04.rom', '4db02c3c'), ('dp-02.rom', '1add423b')]
DIPS = [  # first bit, last bit, name, choices in the order 0, 1, 2 ...
	(7, 7, 'Flip Screen', 'On,Off'), (6, 6, 'Demo Sounds', 'On,Off'), (15, 15, 'Test Mode', 'On,Off'),
	(8, 9, 'Difficulty', 'Hardest,Harder,Easy,Normal'), (10, 11, 'Lives', '6,5,4,3'), (12, 13, 'Bonus Life', '50k,80k 100k,60k 80k,50k 70k'),
	(0, 1, 'Coin A', '1C/4P,1C/3P,1C/2P,1C/1P'), (2, 3, 'Coin B', '4C/1P,3C/1P,2C/1P,1C/1P'),
	(5, 5, 'Start Stage', '4,1'), (4, 4, 'Invulnerability', 'On,Off'),
]
for name, setname, year, maker, zips, fixed, banks, text in SETS:
	l = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{setname}</setname>', '\t<rbf>TheDeep</rbf>', '\t<mameversion>0289</mameversion>',
		f'\t<year>{year}</year>', f'\t<manufacturer>{maker}</manufacturer>', '\t<category>Shooter / Gallery</category>', '\t<rotation>vertical (ccw)</rotation>',
		'\t<players>2</players>', '\t<joystick>8-way</joystick>', '\t<resolution>15kHz</resolution>',
		'\t<buttons names="Drop Left,Drop Right,Start 1P,Start 2P,Coin 1,Pause,Coin 2,Service" default="A,B,Start,R,Select,L,X,Y" count="2"/>', '\t<switches default="BF,FF">']
	l += [f'\t\t<dip bits="{a}" name="{n}" ids="{i}"/>' if a == b else f'\t\t<dip bits="{a},{b}" name="{n}" ids="{i}"/>' for a, b, n, i in DIPS]
	l += ['\t</switches>', f'\t<rom index="0" zip="{zips}" md5="none">']
	part = lambda n, c: f'\t\t<part crc="{c}" name="{n}"/>'
	l += [part(*p) for p in [fixed, SOUND, banks, text, MCU] + COLOURS] + ['\t\t<part repeat="0xC00">00</part>'] + [part(*p) for p in SPRITES + PICTURES]
	l += ['\t</rom>', '</misterromdescription>', '']
	open(os.path.join(out, name + '.mra'), 'w').write('\n'.join(l))
