#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os, zlib
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
COIN = '1 Coin/5 Credits,1 Coin/4 Credits,1 Coin/2 Credits,1 Coin/1 Credit'
# bits 0-7: DSWA, 8-15: DSWB
GAMES = {
 'hyhoo': ('Hayaoshi Taisen Quiz Hyhoo (Japan)', 'BC,FF', [
  ('Difficulty', '0,1', '4 (Easy),3,2,1 (Hard)'),
  ('Quiz Count', '2,3', '20,18,16,12'),
  ('Coinage', '4,5', COIN),
  ('Game Sounds', '6', 'On,Off'),
  ('Show Right Answer', '7', 'Off,On'),
  ('Bonus Game', '8', 'Off,On'),
  ('Sexy Quiz', '9', 'Off,On'),
  ('Picture Quiz', '10', 'Off,On'),
  ('Play Mode', '11', '2 Players,4 Players'),
  ('Medal Payout', '13', 'On,Off'),
  ('Medal Rate', '14,15', '95%,90%,85%,80%')],
  [('hyhoo.1', 'c2852861'), 0x8000, ('hyhoo.2', '1fffcc84'), 'G', 0x80000, ('hyhoo.3', 'b641c5a6')]),
 'hyhoo2': ('Hayaoshi Taisen Quiz Hyhoo 2 (Japan)', '3C,FF', [
  ('Difficulty', '0,1', '4 (Easy),3,2,1 (Hard)'),
  ('Quiz Count', '2,3', '14,12,10,8'),
  ('Coinage', '4,5', COIN),
  ('Game Sounds', '6', 'On,Off'),
  ('Sexy Quiz', '7', 'Off,On'),
  ('Question Viewer', '8', 'On,Off'),
  ('First Questions', '9', 'Set 2,Set 1'),
  ('Character ROM Test', '12', 'On,Off'),
  ('Medal Payout', '13', 'On,Off'),
  ('Medal From', '14,15', '99 Points,85 Points,80 Points,75 Points')],
  [('hyhoo2.2', 'd8733cdc'), ('hyhoo2.1', '4a1d9493'), ('hyhoo2.3', 'd7e82b23'), 'G'] +
  list(zip([f'hyhoo2.s{i:02d}' for i in range(1, 13)], '20f93ff0 82a2b590 a921b5ba ea389c82 89ca44fa f9bebf40 3a219376 ac008d3f 5b364a79 944b01bb 5f4e455b 92a07b8a'.split()))),
}
GFX = [('hy1506-1.1i', '42c9fa34'), ('hy1506-1.2i', '4c14972f'), ('hy1506-1.3i', '4a18c783'), ('hy1506-1.4i', 'df26de46')]
BUTTONS = ('A,B,C,Start,Start 2P,Coin 1,Coin 2,Pause,Service,Test,Memory Reset', 'A,B,X,Start,R,Select,L,Y')

e = lambda s: escape(str(s), {'"': '&quot;'})
os.makedirs(OUT, exist_ok=True)
for name, (title, default, dips, roms) in GAMES.items():
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>',
         '\t<mameversion>0276</mameversion>', '\t<rbf>hyhoo</rbf>', '\t<year>1987</year>', '\t<manufacturer>Nichibutsu</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
         '\t<players>4 (simultaneous)</players>', '\t<joystick>none</joystick>', '\t<num_buttons>3</num_buttons>',
         f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', f'\t<switches default="{default}" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in dips]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{name}.zip" md5="none">']
    for r in roms:
        for q in GFX if r == 'G' else [r]:
            x.append(f'\t\t<part repeat="0x{q:X}">FF</part>' if isinstance(q, int) else f'\t\t<part name="{q[0]}" crc="{q[1]}"/>')
    x += ['\t</rom>', '\t<nvram index="4" size="4096"/>', '</misterromdescription>', '']
    open(os.path.join(OUT, title + '.mra'), 'w').write('\n'.join(x))
