#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COINS = ('Coinage', '0,2', '2C 1C,1C 1C,1C 2C,1C 3C,1C 4C,1C 5C,1C 6C,1C 7C', None)
LIVES = ('Lives', '4', '3,5', None)
CABINET = ('Cabinet', '6', 'Upright,Table', None)
CHEAT = ('Invincibility (cheat)', '7', 'Off,On', None)

# numbers are bytes of padding
GAMES = [
 ('Time Limit', 'timelimt', 0, 1983, '4-way', ('Fire,Start 1P,Start 2P,Coin,Service,Pause', 'A,Start,R,Select,,L'),
  [COINS, LIVES, ('Unknown', '5', 'Off,On', None), CABINET, CHEAT],
  [('t8', '006767ca'), ('t7', 'cbe7cd86'), ('t6', 'f5f17e39'), ('t9', '2d72ab45'),
   ('tl5', '5b782e4a'), ('tl4', 'a32883a9'), 0x6000,
   ('tl11', '46676307'), ('tl10', '2336908a'), ('tl13', '072e4053'), ('tl12', 'ce960389'),
   ('tl1', 'c4007caf'), ('tl2', '4693b849'), ('tl3', '01a9fd95'),
   ('clr.35', '9c9e6073'), ('clr.48', 'a0bcac59'), ('clr.57', '3a9f5394')]),
 ('Progress', 'progress', 1, 1984, '8-way', ('Button 1,Button 2,Button 3,Start 1P,Start 2P,Coin,Service,Pause', 'A,B,X,Start,R,Select,,L'),
  [COINS, LIVES, ('Bonus Life', '5', '20000 100000,50000 200000', None), CABINET, CHEAT],
  [('pg8.bin', 'e8779658'), ('pg7.bin', '5dcf6b6f'), ('pg6.bin', 'f21d2a08'), ('pg9.bin', '052ab4ac'),
   ('pg4.bin', 'b1cc2fe8'), 0x7000,
   ('pg11.bin', 'bd8462e4'), ('pg10.bin', 'c4bbf0b8'), ('pg13.bin', '25ec45be'), ('pg12.bin', 'c837c5f5'),
   ('pg1.bin', '155c8f7f'), ('pg2.bin', 'a6ca4dfc'), ('pg3.bin', '2b21c2fb'),
   ('35.bin', '8c5ca730'), ('48.bin', '12dd62cd'), ('57.bin', '18455a79')]),
]

def mra(title, name, mod, year, stick, buttons, dips, roms):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>timelimit</rbf>', f'\t<year>{year}</year>', '\t<manufacturer>Chuo</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>',
         '\t<players>2 (alternating)</players>', f'\t<joystick>{stick}</joystick>',
         f'\t<buttons names="{e(buttons[0])}" default="{buttons[1]}"></buttons>', '', '\t<switches default="01" base="0">']
    for n, bits, ids, vals in dips:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{name}.zip" md5="none">']
    x += [f'\t\t<part repeat="0x{r:X}">00</part>' if isinstance(r, int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in roms]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
