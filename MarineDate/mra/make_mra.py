#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases'); os.makedirs(OUT, exist_ok=True)
COIN = ','.join(f'1 Coin/{n} Credit{"s" * (n > 1)}' for n in range(1, 9)) + ',' + ','.join(f'{n} Coins/1 Credit' for n in range(2, 10))
# "Bonus Life" is called Unknown in MAME: the program compares the score with 009990 or 004990 at 2D25
DIPS = [('Coin 1', '0,3', COIN), ('Coin 2', '4,7', COIN), ('Lives', '14,15', '3,4,5,6'), ('Cabinet', '11', 'Cocktail,Upright'),
        ('Coin Slots', '12', '1,2'), ('Year Display', '13', 'On,Off'), ('No Wall Collisions (cheat)', '9', 'Off,On'),
        ('Service Mode', '10', 'Off,On'), ('Bonus Life', '8', '10000,5000')]
FF = '\t\t<part repeat="0x800">FF</part>'
ROMS = [('mg01.3d', 'ad09f04d'), ('mg02.4d', '555a2b0f'), ('mg03.5d', '2abc79b3'), ('mg04.6d', 'be928364'), ('mg05.7d', '44cd114a'),
        ('mg06.9d', 'a7e2c69b'), ('mg07.10d', 'b85d1f9a'), None, ('mg11.1f', '50d66dd7'), ('mg10.3f', 'b41251e3'), ('mg09.4f', 'f4c349ca'), None,
        ('mg12.6c', '7c6486d5'), ('mg13.6h', '17817044'), ('mg14.2a', 'f75f4e3a'), ('mg15.1a', 'cd3ab489'), ('mg16.4e', '92c868bc'), ('mg17.bpr', '13261a02')]
x = ['<misterromdescription>', '\t<name>Marine Date</name>', '\t<setname>marinedt</setname>', '\t<mameversion>0289</mameversion>',
     '\t<rbf>marinedt</rbf>', '\t<year>1981</year>', '\t<manufacturer>Taito</manufacturer>', '\t<category>Maze</category>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>', '\t<players>2 (alternating)</players>',
     '\t<joystick>8-way</joystick>', '\t<special_controls>trackball</special_controls>', '\t<num_buttons>1</num_buttons>',
     '\t<buttons names="Ink,Start 1P,Start 2P,Coin 1,Coin 2,Service,Tilt,Pause" default="A,Start,R,Select,L,Y,,X"></buttons>', '',
     '\t<switches default="00,18" base="0">']
x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="marinedt.zip" md5="none">'] + [f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' if r else FF for r in ROMS] + ['\t</rom>', '</misterromdescription>', '']
open(os.path.join(OUT, 'Marine Date.mra'), 'w', newline='\n').write('\n'.join(x))
