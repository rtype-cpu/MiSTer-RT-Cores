#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases'); os.makedirs(OUT, exist_ok=True)
# six switches for each game: 0-3 = bits 0-3 of port 7000, 4 and 5 = bits 6 and 7 of port 6800. Names and values from the programs.
A, B = '2C/1C,1C/1C', '1C/5C,1C/3C'
CAB = 'Upright,Cocktail'
G = [('0 Survival', {'Coin': ('4,5', '1C/1C,1C/2C,2C/1C,Free'), 'Bonus': ('0,1', '10000,30000,20000,40000'), 'Lives': ('2', '3,5'), 'Cabinet': ('3', CAB)}),
     ('1 Moon Cr.', {'Coin 1': ('4', A), 'Coin 2': ('5', B), 'Bonus': ('0', '50000,30000'), 'Cabinet': ('3', CAB)}),
     ('2 Cruiser', {'Coin 1': ('4', A), 'Coin 2': ('5', B), 'Bonus': ('0', '7000,None'), 'Lives': ('2', '3,5'), 'Cabinet': ('3', CAB)}),
     ('3 Rescue', {'Coin 1': ('4', A), 'Coin 2': ('5', B), 'Bonus': ('0', '5000,10000'), 'Cabinet': ('3', CAB)}),
     ('4 Uniwars', {'Coin 1': ('4', A), 'Coin 2': ('5', B), 'Bonus': ('0', '7000,None'), 'Lives': ('2', '3,5'), 'Cabinet': ('3', CAB)}),
     ('5 Batman', {'Coin 1': ('4', A), 'Coin 2': ('5', B), 'Bonus': ('0', '30000,50000'), 'Lives': ('2', '3,5'), 'Cabinet': ('3', CAB)}),
     ('6 UFO', {'Coin 1': ('4', A), 'Coin 2': ('5', B), 'Bonus': ('0', '7000,None'), 'Lives': ('2', '3,5'), 'Cabinet': ('3', CAB)}),
     ('7 Balloon', {'Coin 1': ('4', A), 'Coin 2': ('5', B), 'Bonus': ('0', '15000,20000'), 'Lives': ('2', '2,3'), 'Cabinet': ('3', CAB)}),
     ('8 Omega', {'Coin 1': ('4', A), 'Coin 2': ('5', B), 'Bonus': ('0', '10000,20000'), 'Lives': ('2', '3,5'), 'Cabinet': ('3', CAB)}),
     ('9 Atlantis', {'Coin': ('4', '1C/1C,2C/1C'), 'Lives': ('2', '5,3'), 'Cabinet': ('3', 'Cocktail,Upright')})]
P = [('svt1-a.a1', '5806d0e6'), ('svt2-a.a2', '847c16d0'), ('svt3-a.a3', '63a6990b'), None,
     ('mct1-a.b1', '90a74a0b'), ('mct2-a.b2', '9bb1e8e8'), ('mct3-a.b3', '6d19c439'), ('mct4-a.b4', 'dd029a6e'),
     ('sct1-a.c1', '5068e89c'), ('sct2-a.c2', '96013308'), ('sct3-a.c3', '3c6ef851'), None,
     ('mrt1-a.d1', 'eb63c4e0'), ('mrt2-a.d2', 'e4ba463a'), ('mrt3-a.d3', '62d7b1ce'), None,
     ('uwt1-a.e1', '1379be84'), ('uwt2-a.e2', 'ed8e5260'), ('uwt3-a.e3', '9abd1570'), ('uwt4-b.e4', 'daea5232'),
     ('bmt1-a.f1', '2aecaaa0'), ('bmt2-a.f2', '1972ff4c'), ('bmt3-a.f3', '34c0728d'), ('bmt4-a.f4', 'fc2e8de1'),
     ('rut1-a.h1', '364b0689'), ('rut2-a.h2', 'ed448821'), ('rut3-a.h3', '312d5d37'), ('rut4-a.h4', '2281b279'),
     ('kbt1-a.j1', '6bcdfaef'), ('kbt2-a.j2', '3652c64b'), ('kbt3-a.j3', '946447c6'), None,
     ('omt1-a.k1', '8fc41a53'), ('omt2-a.k2', 'a3073430'), ('omt3-a.k3', 'b0de1fa2'), None,
     ('bat1-a.l1', '5849dd36'), ('bat2-a.l2', 'adc2ce4b'), ('bat3-a.l3', '81270ace'), ('bat4-a.l4', 'bd751ba9'),
     ('syt5-a.a5', '7f804605'), ('svt5-a.a6', 'fff07c86'), ('mct5-a.b5', 'ac1a6a62'), ('mct6-a.b6', 'dc19ec73'),
     ('sct5-a.c5', '272a0037'), ('sct6-a.c6', 'd6b35f01'), ('mrt5-a.d5', 'cc6bb4bc'), ('mrt6-a.d6', '4b4e6c62'),
     ('uwt5-a.e5', '49a1c892'), ('uwt6-a.e6', '9d27e53d'), ('bmt5-a.f5', 'ee71a2de'), ('bmt6-a.f6', 'ea538ab9'),
     ('rut5-a.h5', '6fb16866'), ('rut6-a.h6', '5ae0dc50'), ('kbt5-a.j5', 'ea36f825'), ('kbt6-a.j6', '2b8b46bc'),
     ('omt5-a.k5', '5ab402c8'), ('omt6-a.k6', '2552e470'), ('bat5-a.l5', 'b9701513'), ('bat6-a.l6', '54b423b7'),
     ('clr3.a7', 'aefcf6b1'), ('clr2.b7', '6a0c7d87')] + [('clr1.%s7' % c, '4e3caeab') for c in 'cdefhjkl'] + \
    ['\t\t<part repeat="0xC0">00</part>', ('u1.u1', 'f18006f7'), '\t\t<part repeat="0x500">00</part>', ('tenu2-d.u2', '58c7fe3b')]
FF = '\t\t<part repeat="0x1000">FF</part>'
v = 0
for g in range(10): v |= {0: 0x00, 9: 0x0C}.get(g, 0x10) << 6 * g     # one coin one credit, upright, 3 lives (Balloon 2)
x = ['<misterromdescription>', '\t<name>Ten Spot</name>', '\t<setname>tenspot</setname>', '\t<mameversion>0289</mameversion>',
     '\t<rbf>tenspot</rbf>', '\t<year>1982</year>', '\t<manufacturer>Thomas Automatics</manufacturer>', '\t<category>Shooter</category>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>', '\t<players>2 (alternating)</players>',
     '\t<joystick>8-way</joystick>', '\t<num_buttons>2</num_buttons>',
     '\t<buttons names="Fire,Shield,Start 1P,Start 2P,Coin 1,Coin 2,Next Game,Pause" default="A,B,Start,R,Select,X,Y,L"></buttons>',
     '\t<!-- marked "not working" in MAME: the wiring between the menu board and the game board is deduced -->', '',
     '\t<switches default="%s" base="0">' % ','.join('%02X' % (v >> 8 * i & 255) for i in range(8))]
for g, (n, d) in enumerate(G):
    for k, (b, ids) in d.items(): x.append('\t\t<dip bits="%s" name="%s %s" ids="%s"/>' % (','.join(str(int(q) + 6 * g) for q in b.split(',')), n, k, ids))
x += ['\t</switches>', '', '\t<rom index="0" zip="tenspot.zip" md5="none">'] + [FF if r is None else r if isinstance(r, str) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in P] + ['\t</rom>', '</misterromdescription>', '']
open(os.path.join(OUT, 'Ten Spot.mra'), 'w', newline='\n').write('\n'.join(x))
