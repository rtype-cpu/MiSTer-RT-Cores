#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

DIPS = [('Coin A', '0,1', '1c/1cr,1c/2cr,2c/1cr,Free Play', None), ('Coin B', '2', '1c/5cr,1c/6cr', None),
    ('Lives', '3,4', '3,4,5,Free', None), ('Bonus Life', '5', '10000 + every 100000,20000 + every 100000', None),
    ('Game Repeating', '6', 'Off,On', None), ('Cabinet', '7', 'Upright,Cocktail', '1,0')]
ROMS = [('c1', '62b21739'), ('c2', '9ab1a0fa'), ('c3', 'bb29e100'), ('c4', 'c63d8f97'), ('c5', '4d593942'),
    ('c6', 'fb576963'), ('c7', '2b8c4511'), ('c8', '51cc22a7'),                       # program
    ('c15', '7d7779d1'),                                                              # sound program
    ('c10', '75ddbe56'), ('c9', '2accb821'),                                          # characters
    ('c11', 'd90cd126'), ('c12', 'b3bb39d7'), ('c13', '3004010b'), ('c14', 'fb5f0d31'),   # sprites
    ('c.d19', '220bceeb'), ('c.d18', '7b9ed1b0')]                                     # colours

x = ['<misterromdescription>', '\t<name>Car Jamboree</name>', '\t<setname>carjmbre</setname>', '\t<parent>carjmbre</parent>',
     '\t<mameversion>0289</mameversion>', '\t<rbf>carjamboree</rbf>', '\t<year>1983</year>',
     '\t<manufacturer>Omori Electric Co., Ltd.</manufacturer>', '\t<resolution>15kHz</resolution>',
     '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>', '\t<joystick>4-way</joystick>',
     '\t<buttons names="Speed,Start 1P,Start 2P,Coin A,Coin B,Service,Pause" default="A,Start,R,Select,,,L"></buttons>', '',
     '\t<switches default="80" base="0">']
for n, bits, ids, vals in DIPS:
    x.append(f'\t\t<dip bits="{bits}" name="{n}" ids="{ids}"' + (f' values="{vals}"' if vals else '') + '/>')
x += ['\t</switches>', '', '\t<rom index="0" zip="carjmbre.zip" md5="none">']
x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in ROMS] + ['\t</rom>', '</misterromdescription>', '']
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Car Jamboree.mra'), 'w').write('\n'.join(x))
