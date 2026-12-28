#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# name, bits, choices from value 0 up. The board's switches: 1 = bit 6, 2 = 7,
# 3 = 5, 4 = 4, 5 = 1, 6 = 0, 7 = 3, 8 = 2, ON = 0.
DIPS = [
 ('Difficulty', '0,1', 'Very Hard,Normal,Hard,Easy'),
 ('Demo Sounds', '2', 'On,Off'),
 ('Language', '3', 'French,English'),
 ('Bonus Life', '4', '60000,None'),
 ('Coin 1 / Coin 2', '5', '2C 1C / 1C 1C,1C 1C / 1C 2C'),
 ('Lives', '6,7', '4,3,2,1'),
 ('Cabinet', '8', 'Upright,Table'),
]
DEFAULT = '6B,00'
BUTTONS = ('Fire,Turret,Start 1P,Start 2P,Coin,Coin 2,Pause,Coin 3,Coin 4', 'A,B,Start,R,Select,X,L')
# numbers are bytes of padding
ROMS = [('a-s4-6.bin', '8ebe7317'), ('a-s7-9.bin', '047aee33'), 0x2000, ('a-s5_7.bin', 'dd4800ca'), ('a-s6-8.bin', 'f8801238'),
        ('a-s8-10.bin', '9e826faa'), ('a-b3-1.bin', 'b0f56102'), ('b-r3-14.bin', '4310a815'),
        ('a-d5-2.bin', '0bbf3fdb'), ('a-d6-3.bin', '4398dc21'), ('a-d7-4.bin', 'aca197fc'), ('a-d8-5.bin', '1e6edc17'),
        ('b-m4-11.bin', 'eb88ee1f'), ('b-m5-12.bin', '4c65f399'), ('b-m6-13.bin', 'a5baa413'),
        ('tb-prom.1s8', 'dfaa086c'), ('tb-prom.2r8', 'ec50d674'), ('tb-prom.3p8', '3e70eafd'), ('tb-prom.4k8', '624f40d2')]

def mra():
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', '\t<name>Tank Busters</name>', '\t<setname>tankbust</setname>', '\t<parent>tankbust</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>tankbusters</rbf>', '\t<year>1985</year>', '\t<manufacturer>Tehkan / Valadon Automation</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>',
         '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>',
         f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', f'\t<switches default="{DEFAULT}" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
    x += ['\t</switches>', '', '\t<rom index="0" zip="tankbust.zip" md5="none">']
    x += [f'\t\t<part repeat="0x{r:X}">00</part>' if isinstance(r, int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in ROMS]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, 'Tank Busters.mra'), 'w').write(mra())
