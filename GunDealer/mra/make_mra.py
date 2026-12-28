#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COINS = '5 Coins/1 Credit,4 Coins/1 Credit,3 Coins/1 Credit,2 Coins/1 Credit,1 Coin/4 Credits,1 Coin/3 Credits,1 Coin/2 Credits,1 Coin/1 Credit'
DIPS = [
 ('Unknown SW1:8', '0', 'On,Off'),
 ('Unknown SW1:7', '1', 'On,Off'),
 ('Difficulty', '2,3', 'Hardest,Hard,Medium,Easy'),
 ('Demo Sounds', '4', 'On,Off'),
 ('Unknown SW1:3', '5', 'On,Off'),
 ('Cabinet', '6', 'Upright,Cocktail'),
 ('Flip Screen', '7', 'Off,On'),
 ('Coin A', '8,10', COINS),
 ('Coin B', '11,13', COINS),
 ('Unknown SW2:2,1', '14,15', '0,1,2,3'),
]
BUTTONS = ('Button 1,Button 2,Start 1P,Start 2P,Coin,Coin 2,Service,Pause', 'A,B,Start,R,Select,L,X,Y')
BG = ('3.6p', '01f99de2')
# set, title, kind of board (bit 0 = second board, bit 1 = other order of the input ports), maker, ROMs
SETS = [
 ('gundealr', 'Gun Dealer', 0, 'Dooyong', [('1.3j', '5797e830'), BG, ('2.6b', '7874ec41')]),
 ('gundealra', 'Gun Dealer (alt card set)', 0, 'Dooyong', [('gundeala.1.3j', 'd87e24f1'), ('gundeala.3.6p', '836cf1a3'), ('gundeala.2.6b', '4b5fb53c')]),
 ('gundealrt', 'Gun Dealer (Japan)', 2, 'Dooyong (Tecmo license)', [('1.3j', '1d951292'), BG, ('2.6b', '508ed0d0')]),
 ('gundealrbl', 'Gun Dealer (Yam! Yam! hardware, set 1)', 1, 'Dooyong', [('29.2.am27c512.f10', '7981751e'), BG, ('2.6b', '7874ec41')]),
 ('gundealrbl2', 'Gun Dealer (Yam! Yam! hardware, set 2)', 1, 'Dooyong', [('gd2.512', '91be1d98'), BG, ('gd1.010', '7cbb2b1e')]),
]
e = lambda s: escape(str(s), {'"': '&quot;'})
for i, (s, title, kind, maker, roms) in enumerate(SETS):
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{s}</setname>',
         '\t<mameversion>0276</mameversion>', '\t<rbf>GunDealer</rbf>', '\t<year>1990</year>', f'\t<manufacturer>{e(maker)}</manufacturer>', '\t<category>Puzzle / Cards</category>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
         '\t<players>2</players>', '\t<joystick>4-way</joystick>', '\t<num_buttons>2</num_buttons>',
         f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="2F,FF" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(v)}"/>' for n, b, v in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{kind:02X}</part></rom>', f'\t<rom index="0" zip="{"gundealr.zip" if s == "gundealr" else s + ".zip|gundealr.zip"}" md5="none">']
    x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in roms]
    d = OUT if not i else os.path.join(OUT, '_alternatives', '_Gun Dealer'); os.makedirs(d, exist_ok=True)
    open(os.path.join(d, title.replace('!', '') + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
