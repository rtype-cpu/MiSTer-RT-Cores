#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file (from MAME zaccaria/laserbat.cpp)."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
# where each file goes, and its length
LAYOUT = [(i * 0x800, 0x800) for i in range(9)] + [(0x4800, 0x1000), (0x6000, 0x800), (0x6800, 0x800), (0x7000, 0x800), (0x8000, 0x1000),
          (0x9000, 245), (0xA000, 0x1000), (0xB000, 0x1000), (0xC000, 0x1000)]
T = 'cat_n_mouse_type_0'; S = 'cat_n_mouse_sound_01_mem_n_'
def prog(v, last, crcs): return [(f'{T}{v}_mem_n_{i + 1 if i < 9 else last}.{p}', c) for i, (p, c) in enumerate(zip('7c 6c 5c 3c 2c 7b 6b 5b 3b 2b'.split(), crcs.split()))]
REST = [(T + '1_mem_n_8g.8g', '2b180d4a'), (T + '1_mem_n_10g.10g', 'e5259f9b'), (T + '1_mem_n_11g.11g', '2999f378'), (T + '1_mem_n_14l.14l', '83502383')]
SND = [(S + '1f.1f', '473c44de'), (S + '1d.1d', 'f65cb9d0'), (S + '1e.1e', '1bd90c93')]
GAMES = [
 # title, set, parent, year, ROMs
 ("Cat and Mouse (type 02 program)", 'catnmous', None, 1982,
  prog(2, '10-11', 'd26ec566 02a7e36c ee9f90ee 71b97af9 887a1da2 22e045e9 af330ad2 c7d38401 c4a33f20 3f7d4b89') + REST + [('82s100.10m', '6b724cdb')] + SND),
 ("Cat and Mouse (type 01 program)", 'catnmousa', 'catnmous', 1982,
  prog(1, '10', '0bf9fc06 b0e140a0 7bbc0fe5 0350531d 4a26e963 d8d6a029 ccc871d9 23783b84 e99fce4b 807b7109') + REST + [('cnm_82s100.10m', '6b724cdb')] + SND),
]
# Switch 1 is byte 0, switch 2 byte 1
DIPS = [('Coin A', '0,1', '1 Coin 1 Credit,1 Coin 2 Credits,1 Coin 3 Credits,1 Coin 5 Credits'),
        ('Coin B', '2,3', '1 Coin 2 Credits,1 Coin 3 Credits,1 Coin 5 Credits,1 Coin 7 Credits'),
        ('Lives', '4,5', '2,3,4,5'), ('Infinite Lives', '6', 'Off,On'), ('Demo Sounds', '7', 'Off,On'),
        ('Free Play', '8', 'No Win Play,Win Play'), ('Difficulty', '11,12', 'Easy,Medium,Difficult,Very Difficult'),
        ('Bonus Life', '13,14', 'Off,20000,24000,28000'), ('Coin C', '15', '2 Coins 1 Credit,1 Coin 1 Credit')]
DEFAULT = '90,CF'

def mra(title, name, parent, year, roms):
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x = ['<misterromdescription>', f'\t<name>{title}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>catnmouse</rbf>', f'\t<year>{year}</year>', '\t<manufacturer>Zaccaria</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>2-way horizontal</joystick>',
         '\t<buttons names="Fire,Start 1P,Start 2P,Coin A,Coin B,Coin C,Service,Tilt,Pause" default="A,Start,R,Select,,,,,L"></buttons>', '',
         f'\t<switches default="{DEFAULT}" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    at = 0
    for (a, n), (f, c) in zip(LAYOUT, roms):
        if a > at: x.append(f'\t\t<part repeat="0x{a - at:X}">00</part>')
        x.append(f'\t\t<part name="{f}" crc="{c}"/>'); at = a + n
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
