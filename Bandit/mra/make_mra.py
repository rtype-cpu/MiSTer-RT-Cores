#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
# bit, name, settings from switch value 0 upwards; SW1 first. Names from what the program does with them.
DIPS = [
 ('0', 'Speed Control', 'Pedal,Joystick'), ('1', 'Steering', 'Wheel,Joystick'), ('2', 'SW1-3 (unused)', 'On,Off'), ('3', 'Track Select (debug)', 'Off,On'),
 ('4', 'Flip Screen', 'On,Off'), ('5', 'Intro Sounds', 'Off,On'), ('6', 'After a Crash (debug)', 'Restart,Show Registers'), ('7', 'Enemies', 'On,Off'),
]
BUTTONS = ('Fire,Bomb,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause', 'A,B,Start,-,Select,-,R,L')
e = lambda s: escape(str(s), {'"': '&quot;'})
def pair(parts): return ['\t\t<interleave output="16">', *(f'\t\t\t<part name="{a}" crc="{c}" map="{m}"/>' for (a, c), m in zip(parts, ('01', '10'))), '\t\t</interleave>']
def one(a, c): return [f'\t\t<part name="{a}" crc="{c}"/>']
os.makedirs(OUT, exist_ok=True)
x = ['<misterromdescription>', '\t<name>Bandit (US prototype)</name>', '\t<setname>bandit</setname>', '\t<mameversion>0289</mameversion>', '\t<rbf>Bandit</rbf>', '\t<year>1989</year>',
 '\t<manufacturer>Data East USA</manufacturer>', '\t<category>Driving / Shooter</category>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
 '\t<players>1</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>2</num_buttons>', f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '',
 '\t<switches default="77,FF" base="0">', *(f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for b, n, i in DIPS), '\t</switches>', '', '\t<rom index="0" zip="bandit.zip" md5="none">']
x += pair([('4.4', '01a29133'), ('1.1', 'dc61b11f')]) + pair([('5.5', '7dbfa088'), ('2.2', '3e81e138')]) + pair([('6.6', 'b12e33cc'), ('3.3', '30bf52cf')])
x += one('8.8', 'b0e79b9f') + one('7.7', '69259ca4') + one('mb7122e_a-2.17e', 'a5cda23e') + ['\t\t<part repeat="31744">00</part>']
for a, c in (('25.25', '4047ff81'), ('26.26', '3a0a2f1e'), ('29.29', '32218c8a'), ('30.30', '6a5fe9a9'), ('27.27', '62970304'), ('28.28', 'e018459f'), ('18.18', 'ac38e585'), ('20.20', '2194f737'), ('22.22', 'fcc6cb4d'), ('24.24', 'aa3c33b6'),
 ('15.15', '84c03235'), ('16.16', 'eaa35477'), ('11.11', 'c9e6b57f'), ('12.12', '317f7e4a'), ('13.13', '0c063bec'), ('14.14', '2ebf06d3'), ('9.9', '046f9d58'), ('10.10', '3d2d704e')): x += one(a, c)
open(os.path.join(OUT, 'Bandit (US prototype).mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
