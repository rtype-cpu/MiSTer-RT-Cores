#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
COIN = '1 Coin/1 Credit 5 Coins/6 Credits,2 Coins/1 Credit 3 Coins/2 Credits,4 Coins/1 Credit,3 Coins/1 Credit,2 Coins/1 Credit,1 Coin/1 Credit 2 Coins/3 Credits,1 Coin/2 Credits,1 Coin/1 Credit'
# bit, name, settings from switch value 0 upwards; SW1 first
DIPS = [
 ('0,2', 'Coin 1', COIN), ('3,5', 'Coin 2', COIN), ('6,7', 'Balls', '2,5,4,3'),
 ('8,9', 'Difficulty', 'Very Hard,Hard,Easy,Normal'), ('10,11', 'Extra Ball', 'None,100K and 500K,200K,200K and 800K'),
 ('12', 'Hit Difficulty', 'Difficult,Normal'), ('13', 'Change Software', 'Yes,No'), ('14', 'Demo Sounds', 'Off,On'),
]
MATCH = ('15', 'Match', '1/40,1/20')
BUTTONS = ('Left Flipper,Right Flipper,Shot/Shake L,Shot/Shake R,Start 1-4P,Coin 1,Coin 2,Service,Pause', 'Y,A,X,B,Start,Select,R,L')
SETS = [
 ('Super Pinball Action (US)', 'spbactn', '', [('rom1.bin', '6741bd3f'), ('rom2.bin', '488cc511')]),
 ('Super Pinball Action (Japan)', 'spbactnj', 'spbactn', [('a-u68.1', 'b5b2d824'), ('a-u67.2', '9577b48b')]),
]
e = lambda s: escape(str(s), {'"': '&quot;'})
def pair(parts): return ['\t\t<interleave output="16">', *(f'\t\t\t<part name="{a}" crc="{c}" map="{m}"/>' for (a, c), m in zip(parts, ('01', '10'))), '\t\t</interleave>']
def one(a, c): return [f'\t\t<part name="{a}" crc="{c}"/>']
os.makedirs(OUT, exist_ok=True)
for name, setname, parent, prog in SETS:
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{setname}</setname>'] + ([f'\t<parent>{parent}</parent>'] if parent else [])
    x += ['\t<mameversion>0276</mameversion>', '\t<rbf>SuperPinballAction</rbf>', '\t<year>1991</year>', '\t<manufacturer>Tecmo</manufacturer>',
     '\t<category>Pinball / Adult</category>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>4 (alternating)</players>', '\t<joystick>none</joystick>', '\t<num_buttons>4</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="FF,FF" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for b, n, i in DIPS + ([MATCH] if setname == 'spbactnj' else [])]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{setname}.zip' + (f'|{parent}.zip' if parent else '') + '" md5="none">']
    x += pair(prog) + one('a-u14.3', '57f4c503') + one('a-u19', '87427d7d')
    x += pair([('b-u98', '315eab4d'), ('b-u99', '7b76efd9')]) + one('b-u104', 'b648a40a') + one('b-u105', '0172d79a') + pair([('b-u110', '862ebacd'), ('b-u111', '1cc1379a')])
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
