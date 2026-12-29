#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
C = ['4 Coins/3 Credits', '4 Coins/1 Credit', '3 Coins/4 Credits', '3 Coins/2 Credits', '3 Coins/1 Credit', '2 Coins/5 Credits', '2 Coins/3 Credits', '2 Coins/1 Credit',
     '1 Coin/7 Credits', '1 Coin/6 Credits', '1 Coin/5 Credits', '1 Coin/4 Credits', '1 Coin/3 Credits', '1 Coin/2 Credits', '1 Coin/1 Credit']
# bit, name, settings from switch value 0 upwards; SW1, SW2, SW3
DIPS = [
 ('0,3', 'Coin A', ','.join(['Free Play'] + C)), ('4,7', 'Coin B', ','.join(['Invalid'] + C)),
 ('10', 'Cabinet', 'Upright,Cocktail'), ('11,12', 'Qualify', 'Very Short,Short,Normal,Long'),
 ('13,14', 'Difficulty', 'Hardest,Hard,Normal,Easy'), ('15', 'Demo Sounds', 'On,Off'),
 ('16', 'Flip Screen', 'Off,On'), ('17', 'Upright Controls', 'Dual,Single'), ('18', 'Service Mode', 'On,Off'), ('19', 'Device Type', 'Handle (wheel),Joystick'),
]
BUTTONS = ('Shoot,Jump,Brake,Start 1,Start 2,Coin 1,Coin 2,Service,Gas (wheel mode),Pause', 'A,B,X,Start,R3,Select,L3,L,R,Y')
SETS = [
 ('City Bomber (World)', 'citybomb', '', [('787-g10.15k', '26207530'), ('787-g09.15h', 'ce7de262')]),
 ('City Bomber (Japan)', 'citybombj', 'citybomb', [('787-h10.15k', '66fecf69'), ('787-h09.15h', 'a0e29468')]),
]
DATA = [[('787-g08.15f', '6242ef35'), ('787-g07.15d', '21be5e9e')], [('787-e06.14f', 'c251154a'), ('787-e05.14d', '0781e22d')], [('787-g04.13f', '137cf39f'), ('787-g03.13d', '0cc704dc')]]
e = lambda s: escape(str(s), {'"': '&quot;'})
def pair(parts): return ['\t\t<interleave output="16">', *(f'\t\t\t<part name="{a}" crc="{c}" map="{m}"/>' for (a, c), m in zip(parts, ('01', '10'))), '\t\t</interleave>']
def one(a, c): return [f'\t\t<part name="{a}" crc="{c}"/>']
os.makedirs(OUT, exist_ok=True)
for name, setname, parent, prog in SETS:
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{setname}</setname>'] + ([f'\t<parent>{parent}</parent>'] if parent else [])
    x += ['\t<mameversion>0276</mameversion>', '\t<rbf>CityBomber</rbf>', '\t<year>1987</year>', '\t<manufacturer>Konami</manufacturer>',
     '\t<category>Driving / Shooter</category>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>', '\t<special_controls>steering wheel, pedal</special_controls>', '\t<num_buttons>3</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="FF,53,0E" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for b, n, i in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{setname}.zip' + (f'|{parent}.zip' if parent else '') + '" md5="none">']
    x += pair(prog) + sum((pair(d) for d in DATA), []) + one('787-e02.4h', 'f4591e46') + one('787-e01.1k', 'edc34d01')
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
