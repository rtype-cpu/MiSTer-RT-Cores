#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

HERO_DIPS = ('01', [('Lives', '0,1', '3,4,5,Free Play', '1,2,3,0'), ('One Credit', '2', '1 Play,1 or 2 Plays', None),
    ('Coinage', '3,4', '3c/1cr,2c/1cr,1c/1cr,1c/2cr', '3,2,0,1'), ('Demo Sounds', '5', 'On,Off', None),
    ('Difficulty', '6,7', 'Easy,Medium,Hard,Hardest', None)])
SKI_DIPS = ('05', [('Unknown 1', '0,1', '0,1,2,3', None), ('Cabinet', '2', 'Cocktail,Upright', None),
    ('Coinage', '3,4', '3c/1cr,2c/1cr,1c/1cr,1c/2cr', '3,2,0,1'), ('Demo Sounds', '5', 'On,Off', None),
    ('Unknown 2', '6', 'Off,On', None), ('Unknown 3', '7', 'Off,On', None)])
HERO_BUTTONS = ('Punch,Jump-Kick,Tumbling,Button 4,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause', 'A,B,X,Y,Start,R,Select,,,L')
SKI_BUTTONS = ('Button 1,Button 2,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause', 'A,B,Start,R,Select,,,L')

PICTURES = [('ic21.11', '3a37fb45'), ('ic22.12', 'bc21c002'), 0x4000,
    ('ic114.18', 'fc4183a8'), ('ic113.17', 'd713d7fe'), ('ic112.16', 'dd5170ca'), ('ic111.15', '20f6052e'),
    ('ic99.13', 'a8e2a3f4'), ('ic110.14', '9bc2d568'),
    ('v_ic36_r', '16ae1692'), ('v_ic35_g', 'b3d0a074'), ('v_ic27_b', '353a2d11'), ('v_ic28_m', '7ca273c1'),
    ('v_ic69', '410d6f86'), ('v_ic108', 'd33c02ae'), ('v_ic12', '0de07e89'), ('v_ic15_p', '7e0a0581')]
SOUND = [('5.128', '4e4f3f92'), ('ic49.10', '8c0e43d1'), 0x2000]

# numbers are bytes of padding
GAMES = [
 ('Chinese Hero', 'chinhero', None, 0, 'Taiyo System', HERO_DIPS, HERO_BUTTONS,
  [('ic2.1', '8974bac4'), ('ic3.2', '9b7a02fe'), ('ic4.3', 'e86d4195'), ('ic5.4', '2b629d2c'), ('ic6.5', '35bf4a4f'), 0x2000,
   ('ic31.6', '7c56927b'), ('ic32.7', 'd67b8045'), ('ic47.8', '3c396062'), ('ic48.9', 'b14f2bab'), ('ic49.10', '8c0e43d1'), 0x2000] + PICTURES),
 ('Chinese Hero (older, set 1)', 'chinhero2', 'chinhero', 0, 'Taiyo System', HERO_DIPS, HERO_BUTTONS,
  [('1.128', '68e247aa'), ('2.128', '0346d8c9'), ('3.128', 'a78b8d78'), ('4.128', '6ab2e836')] + SOUND + PICTURES),
 ('Chinese Hero (older, set 2)', 'chinhero3', 'chinhero', 0, 'Taiyo System', HERO_DIPS, HERO_BUTTONS,
  [('1-11-22.ic2', '9b24f886'), ('2-11-22.ic3', '39c66686'), ('3-11-22.ic4', '2d51135e'), 0x2000, ('4-11-22.ic31', '6ab2e836')] + SOUND + PICTURES),
 ('Chinese Heroe (Taito)', 'chinherot', 'chinhero', 0, 'Taiyo System (Taito license)', HERO_DIPS, HERO_BUTTONS,
  [('chtaito1.bin', '2bd64de0'), ('chtaito2.bin', '8fd04da9'), ('chtaito3.bin', 'cd6908e7'), 0x2000, ('chtaito4.bin', '2a012614')] + SOUND + PICTURES),
 ('Dynamic Ski', 'dynamski', None, 1, 'Taiyo System (Nichibutsu license)', SKI_DIPS, SKI_BUTTONS,
  [('dynski.1', '30191160'), ('dynski.2', '5e08a0b0'), ('dynski.3', '29cfd740'), ('dynski.4', 'e1d47776'),
   ('dynski.5', 'e39aba1b'), ('dynski.6', '95780608'), ('dynski.7', 'b88d328b'), ('dynski.8', '8db5e691'), 0x10000,
   ('dynski8.3e', '32c354dc'), ('dynski9.2e', '80a6290c'), 0x4000,
   ('dynski5.14b', 'aa4ac6e2'), ('dynski6.15b', '47e76886'), ('dynski7.14d', 'a153dfa9'), 0x6000,
   ('dynskic.15g', '9333a5e4'), ('dynskic.15f', '3869514b'), ('dynski.4g', '761fe465'), ('dynski.11e', 'e625aa09')]),
]

def mra(title, name, parent, mod, maker, dips, buttons, roms):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>chinesehero</rbf>', '\t<year>1984</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>',
         f'\t<players>2 ({"alternating" if mod else "simultaneous"})</players>', f'\t<joystick>{"2" if mod else "4"}-way</joystick>',
         f'\t<buttons names="{e(buttons[0])}" default="{buttons[1]}"></buttons>', '', f'\t<switches default="{dips[0]}" base="0">']
    for n, bits, ids, vals in dips[1]:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part repeat="0x{r:X}">00</part>' if isinstance(r, int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in roms]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
