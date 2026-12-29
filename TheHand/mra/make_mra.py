#!/usr/bin/env python3
"""Writes the .mra files into ../releases."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases'); os.makedirs(OUT, exist_ok=True)
COMMON = {'gb-03.bin':'f34d90ab','gb-11.bin':'5d5eca1b','gb-02.bin':'65a7e284','prom.1a':'4864a5a0','prom.4c':'4745b5f6','gb-10.bin':'8101915f','gb-09.bin':'619bba76','gb-08.bin':'82f59528'}
SETS = [
 ('The Hand', 'thehand', 'thehand', 'T.I.C.', 'thehand.zip',
  [('hand6.bin','a33b806c'),('hand5.bin','89bcde82'),('hand4.bin','c6844a83')], ('hand12.bin','95773b46'), ('hand1.bin','ccc537e0'), ('hand7.bin','fbf1c5de')),
 ('Got-Ya', 'gotya', 'thehand', 'T.I.C. (Game-A-Tron license)', 'gotya.zip|thehand.zip', None, None, None, None),
]
DIPS = [('1','Cabinet','Upright,Cocktail'),('4','Difficulty','Easy,Hard'),('5','Bonus Life','None,15000'),('6','Lives','3,5'),('7','Game Type','Endless,Normal'),('8','Service Mode','Off,On'),('9','Sound Test','Off,On')]
import re
SRC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gotya_roms.txt')).read().split()
G = dict(zip(SRC[::2], SRC[1::2]))
SETS[1] = SETS[1][:5] + ([(n, G[n]) for n in ('gb-06.bin','gb-05.bin','gb-04.bin')], ('gb-12.bin', G['gb-12.bin']), ('gb-01.bin', G['gb-01.bin']), ('gb-07.bin', G['gb-07.bin']))
for name, st, parent, maker, zips, prg, chars, seq, sp in SETS:
    p = lambda n, c=None: f'\t\t<part name="{n}" crc="{c or COMMON[n]}"/>'
    pad = lambda n: f'\t\t<part repeat="0x{n:X}">FF</part>'
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{st}</setname>', f'\t<parent>{parent}</parent>', '\t<mameversion>0276</mameversion>', '\t<rbf>thehand</rbf>', '\t<year>1981</year>', f'\t<manufacturer>{maker}</manufacturer>',
      '\t<category>Maze</category>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>', '\t<joystick>4-way</joystick>', '\t<num_buttons>3</num_buttons>',
      '\t<buttons names="Rock,Scissors,Paper,Start 1P,Start 2P,Coin,Pause" default="A,B,X,Start,Select,R,L"></buttons>', '', '\t<switches default="A0,00" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for b, n, i in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [p(*q) for q in prg] + [p('gb-03.bin'), p(*chars), p('gb-11.bin'), p(*seq), p('gb-02.bin'), p('prom.1a'), pad(0xE0), p('prom.4c'), pad(0xE00), p('gb-10.bin'), p('gb-09.bin'), p('gb-08.bin'), p(*sp)]
    x += ['\t</rom>', '</misterromdescription>', '']
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x))
