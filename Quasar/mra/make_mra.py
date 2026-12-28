#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file (from MAME zaccaria/quasar.cpp and the manual)."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
A = [('7b_01.bin', '20a7feaf'), ('6b_02.bin', 'c14af4a1'), ('5b_03.bin', '3f051d8b'), ('3b_04.bin', 'e14d04ed'), ('2b_05.bin', 'f2113222')]
B = [('7c_06.bin', 'f7f1267d'), ('6c_07.bin', '772004eb'), ('5c_08.bin', '7a87b6f3'), ('3c_09.bin', 'ef87c2cb'), ('2c_10.bin', 'be6c4f84')]
G = [('6g.bin', 'deb2f4a9'), ('7g.bin', '76222f30'), ('9g.bin', 'fd0a36e9')]
DIPS = [('Coin B', '0,1', '1 Coin 1 Credit,1 Coin 2 Credits,1 Coin 3 Credits,1 Coin 5 Credits'),
        ('Coin A', '2,3', '2 Coins 1 Credit,1 Coin 1 Credit,1 Coin 2 Credits,1 Coin 3 Credits'),
        ('Lives', '4,5', '3,4,5,6'), ('Free Play', '6', 'Off,On'), ('Collision Detection', '7', 'Off,On'),
        ('High Score', '8', 'Normal,Random'), ('Random High Score', '9,10', 'High,Low,Medium,Medium-High'),
        ('Difficulty', '11,12', 'Easy,Medium,Difficult,Very Difficult'), ('Bonus Life', '13,14', 'None,5500,7500,9500'),
        ('Rocket At Edge', '15', 'Wrap,Stop'), ('Sound Test', '16', 'On,Off'), ('Cabinet', '23', 'Upright,Cocktail')]

def mra(title, name, last):
    x = ['<misterromdescription>', f'\t<name>{title}</name>', f'\t<setname>{name}</setname>', '\t<parent>quasar</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>quasar</rbf>', '\t<year>1980</year>', '\t<manufacturer>Zaccaria / Zelco</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>2-way horizontal</joystick>',
         '\t<buttons names="Fire,Forward,Start 1P,Start 2P,Coin A,Coin B,Pause,Service,Tilt" default="A,B,Start,R,Select,,L,,"></buttons>', '',
         '\t<switches default="94,C4,0B" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{"quasara.zip|" if name != "quasar" else ""}quasar.zip" md5="none">']
    fill = '\t\t<part repeat="0xC00">00</part>'
    x += [f'\t\t<part name="{n}" crc="{c}" length="0x400"/>' for n, c in A] + [fill]
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in B[:4] + [last]] + [fill]
    x += [f'\t\t<part name="{n}" crc="{c}" offset="0x400" length="0x400"/>' for n, c in A] + [fill]
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in G + [('12m_q.bin', '1ab8633d')]]
    x += ['\t\t<part repeat="0x600">00</part>', '\t\t<part name="quasar.snd" crc="9e489768"/>']
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

os.makedirs(OUT, exist_ok=True)
for t, n, l in (('Quasar (set 1)', 'quasar', B[4]), ('Quasar (set 2)', 'quasara', ('2c_10a.bin', 'a31c0435'))):
    open(os.path.join(OUT, t + '.mra'), 'w').write(mra(t, n, l))
