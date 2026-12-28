#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# (name, bits, values). Bits 0-7 are switch block B, 8-15 block A, in the order
# of Arcade-StuntAir.sv. Coin 2 and 1 of the names are the two coin slots.
COIN = '1 Coin 1 Play,2 Coins 1 Play,1 Coin 2 Plays,1 Coin 1 Play - 2 Coins 3 Plays'
DIPS = [
 ('Coin 1', '0,1', COIN),
 ('Coin 2', '2,3', COIN),
 ('Bonus Life', '4,5', '10000 20000,30000 50000,20000 30000,50000 100000'),
 ('Lives', '6,7', '2,4,3,5'),
 ('Difficulty', '8,9', 'Easy,Normal,Hard,Hardest'),
 ('Infinite Lives (cheat)', '10', 'Off,On'),
 ('Clear Scores at Power On', '11', 'On,Off'),
 ('Clear Credits and Scores', '12', 'On,Off'),
]
ROMS = [('stuntair.a0', 'f61c4a1d'), ('stuntair.a1', '1546f041'), ('stuntair.a3', '63d00b97'), ('stuntair.a4', '01fe2697'),
        ('stuntair.a6', '6704d05c'), ('stuntair.e14', '641fc9db'), ('stuntair.a9', 'bfd861f5'), ('stuntair.a11', '421fef4c'),
        ('stuntair.a12', 'e6ee7489'), ('stuntair.a13', 'bfdc0d38'), ('stuntair.a15', '4531cab5'),
        ('dm74s287n.11m', 'd330ff90'), ('dm74s287n.11l', '6c98f964'), ('dm74s288n.7a', '5779e751')]
BUTTONS = 'Fast Shot,Slow Shot,Start 1P,Start 2P,Coin 1,Coin 2,Pause'

def mra():
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', '\t<name>Stunt Air</name>', '\t<setname>stuntair</setname>', '\t<parent>stuntair</parent>',
         '\t<mameversion>0276</mameversion>', '\t<rbf>stuntair</rbf>', '\t<year>1983</year>', '\t<manufacturer>Nuova Videotron</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>',
         '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>',
         f'\t<buttons names="{BUTTONS}" default="A,B,Start,R,Select,,L"></buttons>', '',
         '\t<switches default="A0,19" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
    x += ['\t</switches>', '', '\t<rom index="0" zip="stuntair.zip" md5="none">']
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in ROMS]
    return '\n'.join(x + ['\t</rom>', '\t<nvram index="4" size="2048"/>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, 'Stunt Air.mra'), 'w').write(mra())
