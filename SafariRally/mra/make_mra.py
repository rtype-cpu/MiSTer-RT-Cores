#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# first setting is 0, then upwards. Bit 4 is not used by the program.
DIPS = [('Lives', '0,1', '3,4,5,6'), ('Acceleration Rate', '2,3', 'Slowest,Slow,Fast,Fastest'),
        ('Unused', '4', 'Off,On'), ('Bonus Life', '5,6', '3000,5000,7000,9000')]
DEFAULT = 0x24
A = [('rl-01.9', 'cf7703c9'), ('rl-02.1', '1013ecd3'), ('rl-03.10', '84545894'), ('rl-04.2', '5dd12f96')]
B = ('rl-06.3', '24c1cd42')
F = ('rl-07.40', 'ba525203')
GAMES = [
    ('Safari Rally (World)', 'safarir', None, 'SNK (Taito license)', A + [('rl-09.11', 'd066b382'), B, ('rl-10.43', 'c04466c6'), F]),
    ('Safari Rally (Japan)', 'safarirj', 'safarir', 'SNK', A + [('rl-05.11', '935ed469'), B, ('rl-08.43', 'd6a50aac'), F]),
]

for title, name, parent, maker, roms in GAMES:
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x = ['<misterromdescription>', f'\t<name>{title}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0276</mameversion>', '\t<rbf>safarirally</rbf>', '\t<year>1979</year>', f'\t<manufacturer>{maker}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>2-way</joystick>',
         '\t<buttons names="Accelerate,Start 1P,Start 2P,Coin,Pause" default="A,Start,R,Select,L"></buttons>', '',
         f'\t<switches default="{DEFAULT:02X}" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in roms]
    x += ['\t</rom>', '</misterromdescription>', '']
    open(os.path.join(OUT, title + '.mra'), 'w').write('\n'.join(x))
