#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
# bit, name, settings from switch value 0 upwards
DIPS = [('0', 'Lives', '3,5'), ('1', 'Coin 1 / Coin 2', '1C 1C / 1C 5C,1C 2C / 1C 3C'), ('2', 'Bonus Life', '30000 and 60000,Every 30000'),
 ('3', 'Demo Sounds', 'On,Off'), ('4,5', 'Difficulty', 'Easy,Hard,Normal,Very Hard'), ('6', 'Cabinet', 'Cocktail,Upright'), ('7', 'Show Girls', 'Off,On')]
# The program of Jongbou 2 reads other things from its switches: 2 is the points to start with, 4 has one switch,
# and bits 4, 6 and 7 are never read (looked up in the program; MAME shows the list of the first game)
DIPS2 = [DIPS[0], DIPS[1], ('2', 'Points at the start', '30000,15000'), DIPS[3], ('5', 'Difficulty', 'Easy,Hard')]
BUTTONS = ('Shot,Start 1P,Start 2P,Coin 1,Coin 2,Pause', 'A,Start,R,Select,Y,L')
# program high and low, sound, colour table, pictures, red, green, blue, colour numbers low and high
SETS = [
 ('Mahjong Block Jongbou (Japan)', 'jongbou', '00', 'p2.a13:ee59e67a p1.a15:1ab6803e p7.i1:88d74794 p3.i15:8c09cd2a p6.l15:1facee65 p4.j15:56842cfa p5.k15:db0ad6bb r.k2:0563235a g.k1:81fc51f2 b.k3:6dfeba56 l.l10:51676dac h.l9:e6e93b0b'),
 ('Mahjong Block Jongbou 2 (Japan)', 'jongbou2', '01', 'j.b1_ver.2.13a.27c512:22e18446 j.b2_ver.2.16a.27c512:c30d0030 j.b7.1i.27256:88d74794 j.b3.16i.2764:d13a1c02 j.b6.16l.27c512:71c53f95 j.b24.16j.27c512:7dad0bda j.b5.16k.27c512:d68b6412 2.l2.82s129a:aa5c9b97 1.l1.82s129a:15e45cf2 3.l3.82s129a:90de80ca 5.l10.82s129a:f7cdebee 4.l9.82s129a:a2c6204a'),
]
e = lambda s: escape(str(s), {'"': '&quot;'})
os.makedirs(OUT, exist_ok=True)
for name, setname, number, roms in SETS:
    r = [p.rsplit(':', 1) for p in roms.split()]
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{setname}</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>Jongbou</rbf>', '\t<year>1987</year>', '\t<manufacturer>SNK</manufacturer>',
     '\t<category>Breakout / Adult</category>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
     f'\t<players>2{" (simultaneous)" if number == "01" else " (alternating)"}</players>', '\t<joystick>none</joystick>', '\t<special_controls>dial</special_controls>', '\t<num_buttons>1</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="40" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for b, n, i in (DIPS2 if number == '01' else DIPS)]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{number}</part></rom>', f'\t<rom index="0" zip="{setname}.zip" md5="none">', '\t\t<interleave output="16">']
    x += [f'\t\t\t<part name="{e(n)}" crc="{c}" map="{m}"/>' for (n, c), m in zip(r[:2], ('01', '10'))] + ['\t\t</interleave>']
    x += [f'\t\t<part name="{e(n)}" crc="{c}"/>' for n, c in r[2:]]
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
