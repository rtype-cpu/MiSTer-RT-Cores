#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

DIPS = [('Coinage', '0', '1c/1cr,2c/1cr'), ('Swarm Trips', '1', '3,4'), ('Lives', '2,3', '3,4,5,6'),
    ('Bonus Life', '4,5', '10000,40000,30000,50000'), ('High Score Signal (no effect)', '6,7', '10000,30000,40000,50000')]
ROMS = [('1.9a', 'd6f80b0e'), ('2.8a', '708b8eec'), ('3.9b', '7f0b5cb4'), ('4.8b', '8b40a154'),
    ('5.9c', '5279241c'), ('6.8c', '9b84fe3a'), ('7.9d', '95279b25'), ('8.8d', '6a824383'),      # 0000
    ('13.9g', 'dccc386f'), ('14.8g', 'dc9a10c2'), ('15.9h', '55e2950d'), ('16.8h', '567259c4'),  # 3000
    ('74s288.6a', 'ae1f4acd'), ('74s288.6b', 'ae1f4acd')]                                        # masks of the shifter

x = ['<misterromdescription>', '\t<name>Space Guerrilla</name>', '\t<setname>spaceg</setname>', '\t<parent>spaceg</parent>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>spaceguerrilla</rbf>', '\t<year>1979</year>',
     '\t<manufacturer>Omori Electric Co., Ltd.</manufacturer>', '\t<resolution>15kHz</resolution>',
     '\t<rotation>vertical (ccw)</rotation>', '\t<players>2 (alternating)</players>', '\t<joystick>2-way horizontal</joystick>',
     '\t<buttons names="Fire,Start 1P,Start 2P,Coin,Pause" default="A,Start,R,Select,L"></buttons>', '',
     '\t<switches default="00" base="0">']
x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="spaceg.zip" md5="none">']
x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in ROMS] + ['\t</rom>', '</misterromdescription>', '']
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Space Guerrilla.mra'), 'w', newline='\n').write('\n'.join(x))
