#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

# bit, name, settings from switch value 0 upwards
DIPS = [
 ('0,2', 'Coinage', '4 Coins/1 Credit,3 Coins/1 Credit,2 Coins/3 Credits,2 Coins/1 Credit,1 Coin/4 Credits,1 Coin/3 Credits,1 Coin/2 Credits,1 Coin/1 Credit'),
 ('3', 'Bonus Life', 'Every 300000,Every 150000'),
 ('4', 'Lives', '4,3'),
 ('5,6', 'Difficulty', 'Easy,Hardest,Hard,Normal'),
 ('7', 'Service Mode', 'On,Off'),
 ('15', 'Demo Sounds', 'On,Off'),
]
BUTTONS = ('Shoot,Jump,Start 1P,Start 2P,Coin 1,Pause,Coin 2', 'A,B,Start,R,Select,L,X')
SOUND = [('2.u28', '7c2ed174'), ('1.u45', 'c266c6df')]
# program, sprites (two halves of two ROMs), tiles 80 81 78 79, more tiles 50 5 46 49, how often these repeat
SETS = [
 ('Disco Boy', 'discoboy', '', 'Soft Art', [('u2', '44a4fefa'), ('u18', '88d1282d')],
  [('5.u94', 'dbd20836'), ('7.u95', '1d5617a2'), ('6.u124', 'e20d41f8'), ('8.u125', '30be1340')],
  [('u80', '4cc642ae'), ('u81', '9e04274e'), ('u78', '04571f70'), ('u79', '646f0f83')],
  [('u50', '1557ca92'), ('u5', 'a07df669'), ('u46', '764ffde4'), ('u49', '0b6c0d8d')], 2),
 ('Disco Boy (Promat license)', 'discoboyp', 'discoboy', 'Soft Art / Promat', [('discob.u2', '7f07afd1'), ('discob.u18', '05f0daaf')],
  [('discob.u94', 'c436f1e5'), ('discob.u95', 'ddea540e'), ('discob.u124', '0b0bf653'), ('discob.u125', 'fcac2cb8')],
  [('discob.u80', '48a7ebdf'), ('discob.u81', '9ca358e1'), ('discob.u78', '2b39eb08'), ('discob.u79', '77ffc6bf')],
  [('discob.u50', 'ea7231db'), ('discob.u5', 'afeefecc'), ('discob.u46', '835c513b'), ('discob.u49', '9f884db4')], 1),
 ('DJ Girl (Promat license)', 'djgirl', 'discoboy', 'Soft Art / Promat', [('djgirl.u2', '95912ee3'), ('djgirl.u18', '05f0daaf')],
  [('djgirl.u94', 'c436f1e5'), ('djgirl.u95', 'ddea540e'), ('djgirl.u124', '0b0bf653'), ('djgirl.u125', 'fcac2cb8')],
  [('djgirl.u80', '74f18c8b'), ('djgirl.u81', '077ccd1c'), ('djgirl.u78', '746bcf74'), ('djgirl.u79', 'a17e04f8')],
  [('djgirl.u50', '02a52a90'), ('djgirl.u5', '39abacac'), ('djgirl.u46', '3853d794'), ('djgirl.u49', 'b3f580c5')], 1),
]

e = lambda s: escape(str(s), {'"': '&quot;'})
def together(parts):
    n = len(parts)
    return [f'\t\t<interleave output="{8 * n}">'] + [f'\t\t\t<part name="{a}" crc="{c}" map="{"".join("1" if n - 1 - k == i else "0" for k in range(n))}"/>' for i, (a, c) in enumerate(parts)] + ['\t\t</interleave>']
os.makedirs(OUT, exist_ok=True)
for name, setname, parent, maker, prog, spr, tiles, more, times in SETS:
    zips = f'{setname}.zip' + (f'|{parent}.zip' if parent else '')
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{setname}</setname>'] + ([f'\t<parent>{parent}</parent>'] if parent else [])
    x += ['\t<mameversion>0276</mameversion>', '\t<rbf>discoboy</rbf>', '\t<year>1993</year>', f'\t<manufacturer>{maker}</manufacturer>',
     '\t<category>Shooter / Adult</category>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (simultaneous)</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>2</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="FF,7F" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for b, n, i in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{a}" crc="{c}"/>' for a, c in prog + SOUND]
    x += together(spr[:2]) + together(spr[2:]) + together(tiles) + together(more) * times
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
