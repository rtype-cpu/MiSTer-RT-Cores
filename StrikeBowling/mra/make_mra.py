#!/usr/bin/env python3
"""Writes the .mra file into ../releases."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
COIN = ','.join(['1 Coin/1 Credit'] + [f'1 Coin/{n} Credits' for n in range(2, 9)] + [f'{n} Coins/1 Credit' for n in range(2, 10)])
DIPS = [('Coin A', '0,3', COIN), ('Coin B', '4,7', COIN), ('Cabinet', '8', 'Cocktail,Upright'), ('Coin Slots', '9', '1,2'),
        ('Year Display', '10', 'On,Off'), ('Replay', '11,12', 'None,200/220/300,220/240/300,240/260/300'), ('Pin Rows', '13', 'Normal,Closer'),
        ('Ball Control Check', '14', 'Off,On'), ('Video Test', '15', 'Off,On')]
# Replay and Pin Rows are unknown in MAME, their use comes from the program.
ROMS = [('kb01.6h', 'dd5d411a'), ('kb02.5h', '75d3c45f'), ('kb03.3h', '955fbfb8'), ('kb04.10k', '1c27adc1'), ('kb05.9k', '4b4d9569'),
        ('kb06.7k', 'd89ba78b'), ('kb07.6k', '9fb5db1a'), ('kb08.7m', 'e949e441'), ('kb09.6m', 'e29191a6')]
x = ['<misterromdescription>', '\t<name>Strike Bowling</name>', '\t<setname>sbowling</setname>', '\t<mameversion>0289</mameversion>',
     '\t<rbf>strikebowling</rbf>', '\t<year>1982</year>', '\t<manufacturer>Taito</manufacturer>', '\t<resolution>15kHz</resolution>',
     '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>', '\t<joystick>trackball</joystick>',
     '\t<buttons names="Button,Start 1P,Start 2P,Coin,Service,Pause" default="A,Start,R,Select,X,L"></buttons>', '', '\t<switches default="00,01" base="0">']
x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="sbowling.zip" md5="none">']
x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in ROMS]
x += ['\t</rom>', '</misterromdescription>', '']
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Strike Bowling.mra'), 'w', newline='\n').write('\n'.join(x))
