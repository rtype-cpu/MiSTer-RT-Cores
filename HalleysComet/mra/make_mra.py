#!/usr/bin/env python3
"""Writes the .mra files into ../releases"""
import os
from xml.sax.saxutils import escape
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
A = [('a62_01.30', 'a5e82b3e'), ('a62_02.31', '25f5bcd3')]
SND = [('a62_13.5', '7ce290db'), ('a62_14.4', 'ea74b1a2')]
def gfx(ic79): return [('a62_12.78', 'c5834a7a'), ('a62_10.77', '3ae7231e'), ('a62_08.80', 'b9210dbe'), ic79,
	('a62_11.89', 'd0e9974e'), ('a62_09.88', 'e93ef281'), ('a62_07.91', '64c95e8b'), ('a62_05.90', 'c3c877ef')]
J79 = ('a62_06.79', '600be9ca')
SETS = [  # name, setname, year, manufacturer, zip, program ROMs, IC79
	("Halley's Comet (US)", 'halleysc', 1986, 'Taito America (Coin-It license)', 'halleysc.zip', A + [('a62-15.52', 'e65d8312'), ('a62_04.50', 'fad74dfe')], ('a62-16.79', '1165a622')),
	("Halley's Comet (Japan, rev 1)", 'halleyscj', 1986, 'Taito', 'halleyscj.zip|halleysc.zip', A + [('a62_03-1.52', 'e2fffbe4'), ('a62_04.50', 'fad74dfe')], J79),
	("Halley's Comet (Japan)", 'halleyscja', 1986, 'Taito', 'halleyscja.zip|halleysc.zip', A + [('a62_03.52', '8e90a97b'), ('a62_04.50', 'fad74dfe')], J79),
	("Halley's Comet (Japan, prototype)", 'halleyscjp', 1985, 'Taito', 'halleyscjp.zip|halleysc.zip', [('p_0_19f8.30', '10acefe8'), ('p_1_87b4.31', '1fe05cff'), ('p_2_aaaa.52', 'de4a14f0'), ('p_3_0341.50', 'b4b2b4f1')], J79),
	("Halley's Comet '87", 'halleysc87', 1986, 'Taito', 'halleysc87.zip|halleysc.zip', [('a62-17.30', 'fa2a58a6'), ('a62-18.31', 'f3a078e6'), ('a62-19.52', 'e8bb695c'), ('a62-20.50', '59ed52cd')], J79),
]
DIPS = [  # first bit, last bit, name, choices in the order 0, 1, 2 ...
	(1, 1, 'Flip Screen', 'On,Off'), (3, 3, 'Demo Sounds', 'Off,On'), (2, 2, 'Test Mode', 'On,Off'),
	(8, 9, 'Difficulty', 'Hardest,Hard,Easy,Medium'), (10, 11, 'Bonus Life', '100k 600k 500k+,200k 1200k 1000k+,200k 1000k 800k+,200k 800k 600k+'),
	(12, 13, 'Lives', '4 no bonus,4,2,3'), (4, 5, 'Coin A', '2C/3P,2C/1P,1C/2P,1C/1P'), (6, 7, 'Coin B', '2C/3P,2C/1P,1C/2P,1C/1P'),
	(0, 0, 'Cabinet', 'Upright,Cocktail'), (29, 29, 'Coin Slots', '1,2'),
	(18, 20, 'Start Area (hold Start)', '22 Saturn,19 Uranus,16 Neptune,13 Pluto,10 Sun,7 Mercury,4 Venus,1 Earth'),
	(22, 22, 'Invincible (hold Start)', 'On,Off'), (23, 23, 'Endless Lives (hold Start)', 'On,Off'), (17, 17, 'Free Play (hold Start)', 'On,Off'),
]
for name, setname, year, maker, zips, prog, ic79 in SETS:
	l = ['<misterromdescription>', f'\t<name>{escape(name)}</name>', f'\t<setname>{setname}</setname>', '\t<rbf>HalleysComet</rbf>', '\t<mameversion>0289</mameversion>',
		f'\t<year>{year}</year>', f'\t<manufacturer>{escape(maker)}</manufacturer>', '\t<category>Shooter / Flying Vertical</category>', '\t<rotation>vertical (cw)</rotation>',
		'\t<players>2</players>', '\t<joystick>8-way</joystick>', '\t<resolution>15kHz</resolution>',
		'\t<buttons names="Fire,Hyperspace,Start 1P,Start 2P,Coin,Pause,Coin 2,Service,Tilt" default="A,B,Start,R,Select,L" count="2"/>', '\t<switches default="FE,FF,FF,FF">']
	l += [f'\t\t<dip bits="{a}" name="{n}" ids="{i}"/>' if a == b else f'\t\t<dip bits="{a},{b}" name="{n}" ids="{i}"/>' for a, b, n, i in DIPS]
	l += ['\t</switches>', f'\t<rom index="0" zip="{zips}" md5="none">']
	for group in (prog, gfx(ic79), SND): l += [f'\t\t<part crc="{c}" name="{n}"/>' for n, c in group]
	l += ['\t</rom>', '</misterromdescription>', '']
	open(os.path.join(out, name + '.mra'), 'w').write('\n'.join(l))
