#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
COIN = '1 Coin/{} Credits,2 Coins/1 Credit,1 Coin/2 Credits,1 Coin/1 Credit'
LF = [('Lives', '0,1', '4,2,3,1'), ('Clear Doors on New Life', '2', 'No,Yes'), ('Free Play', '4', 'On,Off'),
      ('Continue', '5', 'Yes,No'), ('Coinage', '6,7', COIN.format(3)),
      ('Difficulty', '8,9', 'Hardest,Normal,Hard,Easy'), ('Demo Sounds', '11', 'On,Off')]
TM = [('Lives', '0,1', '4,2,3,1'), ('Continue', '2', 'Yes,No'), ('SW1-4 (unknown)', '3', 'On,Off'), ('Free Play', '4', 'On,Off'),
      ('SW1-6 (unknown)', '5', 'On,Off'), ('Coinage', '6,7', COIN.format(4))]
TM1 = TM + [('Cabinet', '8', 'Cocktail,Upright'), ('Demo Sounds', '9', 'Off,On'), ('SW2-3 (unknown)', '10', 'On,Off'),
      ('SW2-4,5 (delay)', '11,12', 'Longest,Short,Long,Shortest')]
P = [('3.32', '8a27fc0a'), ('4.33', 'e1a137d3'), ('5.34', '7816925f'), ('6.8', '61b3baaa'), ('7.9', '88aaff58'), ('8.10', '8c73baa1')]
Q = [('3.ic32', '223b4435'), ('4.ic33', '96dcc2f3'), ('5.ic34', 'b8667a6b'), ('6.ic8', 'd257382f'), ('7.ic9', 'feb1b974'), ('8.ic10', 'fc6808bf')]
TM2 = [(n, b, '4 Coins/1 Credit,2 Coins/1 Credit,3 Coins/1 Credit,1 Coin/1 Credit' if n == 'Coinage' else i) for n, b, i in TM]   # seen in the running game; MAME has the names of set 1
GAMES = [
 ('Lady Frog', 'ladyfrog', '1990', 'Mondial Games', 'ladyfrog.zip', '01', 'DA,F5', LF, ('2.107', 'fa4466e6'), ('1.115', 'b0932498'), P),
 ('Touche Me (set 1)', 'toucheme', '1990', 'Unknown', 'toucheme.zip', '00', 'FA,FF', TM1, ('2.ic107', '26f4580b'), ('1.ic115', '902589aa'), Q),
 ('Touche Me (set 2, harder)', 'touchemea', '1990', 'Unknown', 'touchemea.zip|toucheme.zip', '00', 'FA,FF', TM2, ('2.ic107', '4e72312d'), ('1.ic115', '902589aa'), Q)]
BUTTONS = ('Fire,Start 1P,Start 2P,Coin,Pause', 'A,Start,R,Select,L')
e = lambda s: escape(str(s), {'"': '&quot;'})
os.makedirs(OUT, exist_ok=True)
for name, setn, year, maker, zips, game, dflt, dips, m, s, g in GAMES:
    x = ['<misterromdescription>', f'\t<name>{e(name)}</name>', f'\t<setname>{setn}</setname>', '\t<mameversion>0276</mameversion>',
         '\t<rbf>ladyfrog</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{maker}</manufacturer>', '\t<resolution>15kHz</resolution>',
         '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>', '\t<players>2 (alternating)</players>', '\t<joystick>4-way</joystick>',
         '\t<num_buttons>1</num_buttons>', f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '',
         f'\t<switches default="{dflt}" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in dips]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{game}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in (m, s)]
    for k in range(3):  # even byte from the second three ROMs, odd byte from the first three
        x += ['\t\t<interleave output="16">', f'\t\t\t<part name="{g[k + 3][0]}" crc="{g[k + 3][1]}" map="01"/>',
              f'\t\t\t<part name="{g[k][0]}" crc="{g[k][1]}" map="10"/>', '\t\t</interleave>']
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
