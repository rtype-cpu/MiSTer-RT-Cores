#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All facts about the sets are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
PROG = [('6221-05_u5-0e.u5', '97b8d320'), ('6221-05_u6-0e.u6', '2e86288d'), ('trvs_u39.u39', 'b9d9a80e'), ('trvs_u38.u38', '8348083e'), ('trvs_u37.u37', 'b4d3c9f4'), ('trvs_u40a.u40', 'fbfae092')]
Q2 = [('ent-101.01a', '3825ac47'), ('ent-101.02a', 'a0153407'), ('ent-101.03a', '755b16ab'), ('gen-101.01a', '74d14039'), ('gen-101.02a', 'b1b930d8'), ('spo-101.01a', '9dc4ba98'), ('spo-101.02a', '9c106ad9'), ('spo-101.03a', '3d69c3a3')]
FF = lambda n: (None, n)          # empty part of a socket
Q3 = [('spo-002_01', '974dca96'), ('spo-002_02', 'e15ef8d0'), ('spo-002_03', '503115a1'), ('ent-002_01', '0e4fe73d'), ('ent-002_02', 'f56c0935'), ('ent-002_03', '057f6676'), ('gen-002_01', '1fa46b86'), ('gen-002_02', 'b395cd97'), ('sex-002_01', '15d16703'), ('sex-002_02', '647f3394')]
Q1 = [('ent-001_01', 'c68ce954'), ('ent-001_02', 'aac4ff63'), ('gen-001_01', '5deb1900'), FF(0x4000), ('gen-001_02', 'd2b53b6a'), ('spo-001_01', '7b56315d'), ('spo-001_02', '148b63ee'), ('spo-001_03', 'a6af8e41'), FF(0x18000)]
PROG1 = [('6221-02_u5.u5', 'fd3531ac'), ('6221-02_u6.u6', '29e43d0e')] + PROG[2:5] + [('trvs_u40.u40', '1f0ff6e0')]
# name of the file, name, set, zip, key of the question board, ROMs in the order of sockets, program, characters
SETS = [
    ('Trivia Whiz Edition 3 (Vertical)', 'Trivia ? Whiz Edition 3 (6221-04, U5-0E, Vertical)', 'trvwz3v', 'trvwz3v.zip|trvwz3.zip', 0, Q3 + PROG),
    ('Trivia Whiz (Vertical)', 'Trivia ? Whiz (6221-02, Vertical)', 'trvwzv', 'trvwzv.zip|trvwz.zip', 0, Q1 + PROG1),
    ('Trivia Whiz Edition 2', 'Trivia ? Whiz Edition 2 (6221-05)', 'trvwz2', 'trvwz2.zip', 2, Q2 + [('sex-101.01a', '301d65c2'), ('sex-101.02a', '2596091b')] + PROG),
    ('Trivia Whiz Edition 2 (Alt Sex trivia)', 'Trivia ? Whiz Edition 2 (6221-05, Alt Sex trivia)', 'trvwz2a', 'trvwz2a.zip|trvwz2.zip', 2, Q2 + [('merit2_4.0', '069b59a3'), ('merit2_4.1', '938d319f')] + PROG),
]
DIPS = [
    ('0', 'Demo Sounds', 'On,Off'),
    ('1', 'Answers Shown', 'On,Off'),
    ('2', 'On 0 Points', 'Game Over,Continue'),
    ('3', 'Coin A', '2 Coins/1 Credit,1 Coin/1 Credit'),
    ('4', 'Coin Lockout at', '10 Credits,2 Credits'),
    ('5', 'Coin Lockout', 'On,Off'),
    ('6', 'Cabinet', 'Cocktail,Upright'),
    ('7', 'Cocktail Type', 'Single Side,Regular'),
]
for file, name, setname, zips, key, roms in SETS:
    dips = list(DIPS)
    if setname == 'trvwzv': del dips[7]                              # 6221-02 never reads the last switch
    else: dips[0] = ('0', 'Demo Sounds (no effect)', 'On,Off')      # 6221-04 and -05 never call the routine that reads it
    x = ['<misterromdescription>', f'\t<name>{escape(name)}</name>', f'\t<setname>{setname}</setname>', '\t<rbf>triviawhiz</rbf>', '\t<mameversion>0276</mameversion>', '\t<year>1985</year>',
         '\t<manufacturer>Merit</manufacturer>', '\t<category>Quiz</category>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>', '\t<resolution>15kHz</resolution>', '\t<players>4</players>', '\t<num_buttons>5</num_buttons>',
         '\t<buttons names="Answer A,Answer B,Answer C,Answer D,Answer E,Coin 1,Coin 2,Pause,Books,Service" default="A,B,X,Y,R,Select,Start,L"/>', '\t<switches default="FE" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for b, n, i in dips]
    x += ['\t</switches>', f'\t<rom index="1"><part>{key:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{escape(n)}" crc="{c}"/>' if n else f'\t\t<part repeat="0x{c:X}">FF</part>' for n, c in roms]
    x += ['\t</rom>', '\t<nvram index="4" size="2048"/>', '</misterromdescription>', '']
    open(os.path.join(OUT, file + '.mra'), 'w').write('\n'.join(x))
