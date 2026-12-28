#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file (from MAME dai3wksi.cpp)."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COLOR = [('Switch 1 (cyan becomes white)', '0', 'Off,On'), ('Switch 2 (cyan becomes white)', '1', 'Off,On')]
SW7 = ('Switch 7 (unknown)', '4', 'Off,On')
SCORES = ('20', [('High Score Table', '5', 'On,Off')])
def parts(names, crcs): return list(zip(names, crcs.split()))
TVG = lambda n: [f'tvg_{n + i}.{6 + i}' for i in range(4)]

GAMES = [
 # title, set, parent, maker, turned, board settings, switches, ROMs
 # board settings: bit 0 no colours, bit 1 protection, bit 2 Taito's picture, bit 3 Runaway's colours; active low bits of both ports
 ('Dai 3 Wakusei', 'dai3wksi', None, 'Sun Electronics', 'ccw', '00 00 00',
  ('00', COLOR + [SW7, ('Switch 8 (unknown)', '5', 'Off,On')]), parts(TVG(13), '8e8b40b1 d48cbabe cf44bd60 ae723f56')),
 ('Warp-1', 'warp1', None, 'Sun Electronics', 'ccw', '02 14 F0', SCORES,
  parts(TVG(23), 'c956b3a8 6cca323d 5aa6eb1e 840c1a75')),
 ('Warp-1 (Taito)', 'warp1t', 'warp1', 'Sun Electronics (Taito license)', 'cw', '06 14 F0', SCORES,
  parts(TVG(23), '2025a316 6cca323d 5aa6eb1e 6bf25327')),
 ('Warp-1 (bootleg, black and white)', 'warp1bl', 'warp1', 'bootleg (Igleck)', 'ccw', '01 DF FF', SCORES,
  parts('0123456', 'd4383a9a 6005eddc 76ea7ebc 0c34ef33 41ffad36 f67a1e1d 44e9327f')),
 ('Runaway', 'runaways', None, 'Sun Electronics', 'ccw', '08 00 00',
  ('00', [SW7, ('Lives', '5', '4,3')]), parts(('gf10', 'gf11', 'gf12'), '3d8ace0a a67b889f 10350c4c')),
]

def mra(title, name, parent, maker, turned, board, dips, roms):
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x = ['<misterromdescription>', f'\t<name>{title}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>dai3wakusei</rbf>', '\t<year>1979</year>', f'\t<manufacturer>{maker}</manufacturer>',
         '\t<resolution>15kHz</resolution>', f'\t<rotation>vertical ({turned})</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>4-way</joystick>',
         f'\t<buttons names="{"High Speed" if name == "runaways" else "Fire"},Start 1P,Start 2P,Coin,Test,Pause" default="A,Start,R,Select,,L"></buttons>', '',
         f'\t<switches default="{dips[0]}" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in dips[1]]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{board}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in roms]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
