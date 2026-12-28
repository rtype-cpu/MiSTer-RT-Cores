#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# Names and values as in the manual sheet G2500236A
DIPS = [('Coinage', '0,2', '2C 1C,1C 1C,1C 2C,1C 3C,1C 4C,1C 5C,1C 6C,1C 7C'),
        ('Timer Speed', '3,4', '70% (Fast),80%,90%,100% (Slow)'),
        ('Bonus Points', '5', '200000,400000'),
        ('Cabinet', '6', 'Upright,Table'),
        ('Test Mode', '7', 'Hit,No Hit')]
ROMS = [('sr8', '4a1f0a6c'), ('sr7', '523ee717'), ('sr4', '300370ae'), ('sr5', 'c5bca683'),
        ('sr6', '563bab28'), ('sr3', '4b9d2ec5'), ('sr2', '6fe18e1d'), ('sr1', 'f2ae64b3'),
        ('1', 'caf12fa2'), ('2', '2b3c638e'), ('3', '2abdb5f4'), ('sr9', '1c5dba78'),
        ('sr10', 'a57ac8d0'), ('sr11', 'aa7ec7b2'), ('sr15', '744f3405'), ('sr16', '3e1a876b'),
        ('sr12', '81494fe8'), ('sr13', '63e94648'), ('sr14', '277a70af'),
        ('clr.1b', '87a79fe8'), ('clr.9c', '10d63240'), ('clr.8a', '917eabcd')]

x = '''<misterromdescription>
	<name>Super Rider</name>
	<setname>suprridr</setname>
	<parent>suprridr</parent>
	<mameversion>0289</mameversion>
	<rbf>superrider</rbf>
	<year>1983</year>
	<manufacturer>Taito (Venture Line license)</manufacturer>
	<resolution>15kHz</resolution>
	<rotation>vertical (cw)</rotation>
	<players>2 (alternating)</players>
	<joystick>4-way</joystick>
	<buttons names="Accelerate,Jump,Start 1P,Start 2P,Coin,Service,Pause" default="A,B,Start,R,Select,,L"></buttons>

	<switches default="01" base="0">
'''
x += ''.join(f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>\n' for n, b, i in DIPS)
x += '\t</switches>\n\n\t<rom index="0" zip="suprridr.zip" md5="none">\n'
x += ''.join(f'\t\t<part name="{n}" crc="{c}"/>\n' for n, c in ROMS)
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Super Rider.mra'), 'w').write(x + '\t</rom>\n</misterromdescription>\n')
