#!/usr/bin/env python3
"""Writes the .mra file into ../releases."""
import os, zipfile, zlib
here = os.path.dirname(os.path.abspath(__file__))
TITLE = 'Oh! Paipee (Japan 890227)'
ROMS = [('02.3h', '2b6c9afc'), ('01.2k', '6ea76e01'), ('03.8c', '33b12763'), ('04.8d', '303fcf10'), ('05.8f', 'ce394575'), ('06.8f', '9d943b6e'),
        ('07.8h', '40c25d2f'), ('08.8j', '65520a0e'), ('09.8k', '3f4940f9'), ('10.8l', '325c80ff'), ('11.8m', 'd779661b')]
# bits 0-7: DSWA, 8-15: DSWB. A switch that is on reads 0, so the first name belongs to "on".
DIPS = [('Difficulty (added name)', '0,1', '4 (Hard),3,2,1 (Easy)'), ('Coinage', '2', '1 Coin/2 Credits,1 Coin/1 Credit'), ('Demo Sounds', '3', 'On,Off'),
        ('Game Sounds', '4', 'On,Off'), ('Flip Screen', '5', 'On,Off'), ('DIP 1-7', '6', 'On,Off'), ('Character Test', '7', 'On,Off')] + \
       [(f'DIP 2-{i + 1}', str(8 + i), 'On,Off') for i in range(8)]
BUTTONS = ('Button 1,Button 2,Coin 1,Coin 2,Service,Pause', 'A,B,Select,R,Y,L')
x = ['<misterromdescription>', f'\t<name>{TITLE}</name>', '\t<setname>ohpaipee</setname>', '\t<mameversion>0276</mameversion>', '\t<rbf>ohpaipee</rbf>',
     '\t<year>1989</year>', '\t<manufacturer>Nichibutsu</manufacturer>', '\t<category>Puzzle / Adult</category>', '\t<resolution>15kHz</resolution>',
     '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>', '\t<players>1</players>', '\t<joystick>4-way</joystick>',
     '\t<num_buttons>2</num_buttons>', f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="E7,FF" base="0">']
x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
x += ['\t</switches>', '', '\t<rom index="0" zip="ohpaipee.zip" md5="none">'] + [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in ROMS] + ['\t</rom>', '</misterromdescription>', '']
os.makedirs(here + '/../releases', exist_ok=True)
open(f'{here}/../releases/{TITLE}.mra', 'w').write('\n'.join(x))
z = os.path.expanduser('~/roms/ohpaipee.zip')
if os.path.exists(z):
    z = zipfile.ZipFile(z)
    for n, c in ROMS: assert f'{zlib.crc32(z.read(n)):08x}' == c, n
