#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

DIPS = [('Coin A', '0,1', '2C 1C,1C 1C,1C 2C,Free Play', '0,2,1,3'), ('Coin B', '2', '1C 3C,1C 6C', None),
        ('Lives', '3,4', '2,3,4,5', None), ('Bonus Life', '5', 'Off,On', None), ('Unknown', '6', 'Off,On', None)]
CABINET = [('Cabinet', '7', 'Table,Upright', None)]
UNKNOWN = [('Unknown 2', '7', 'Off,On', None)]
BUTTONS = ('Button 1,Button 2,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause', 'A,B,Start,R,Select,X,,L')

# title, set, game byte (0 Space Force, 1 Meteors, 2 one set of controls), year, maker, monitor, switches, default, ROMs
# ROMs: program (0x2000-0x27FF is empty), sound, red, green, blue
GAMES = [
 ('Space Force', 'spcforce', 0, 1980, 'Venture Line', 'vertical (ccw)', DIPS + CABINET, 0xAA,
  [('m1v4f.1a', '7da0d1ed'), ('m2v4f.1c', '25605bff'), ('m3v5f.2a', '6f879366'), ('m4v5f.2c', '7fbfabfa'), 0x800,
   ('m6v4f.3c', '12128e9e'), ('m7v4f.4a', '978ad452'), ('m8v4f.4c', 'f805c3cd'), ('vm5.k10', '8820913c'), 0x800,
   ('rm1v2.6s', '8e3490d7'), ('rm2v1.7s', 'fbbfa05a'), ('gm1v2.6p', '4f574920'), ('gm2v1.7p', '0cd89ce2'),
   ('bm1v2.6m', '130869ce'), ('bm2v1.7m', '472f0a9b')]),
 ('Space Force (set 2)', 'spcforc2', 2, 1980, 'Elcon (bootleg?)', 'vertical (ccw)', DIPS + UNKNOWN, 0x2A,
  [('spacefor.1a', 'ef6fdccb'), ('spacefor.1c', '44bd1cdd'), ('spacefor.2a', 'fcbc7df7'), ('vm4', 'c5b073b9'), 0x800,
   ('spacefor.3c', '9fd52301'), ('spacefor.4a', '89aefc0a'), ('m8v4f.4c', 'f805c3cd'), ('vm5.k10', '8820913c'), 0x800,
   ('spacefor.6s', '848ae522'), ('rm2v1.7s', 'fbbfa05a'), ('spacefor.6p', '95446911'), ('gm2v1.7p', '0cd89ce2'),
   ('bm1v2.6m', '130869ce'), ('bm2v1.7m', '472f0a9b')]),
 ('Meteoroids', 'meteor', 2, 1981, 'Venture Line', 'vertical (ccw)', DIPS + UNKNOWN, 0x2A,
  [('vm1', '894fe9b1'), ('vm2', '28685a68'), ('vm3', 'c88fb12a'), ('vm4', 'c5b073b9'), 0x800,
   ('vm6', '9969ec43'), ('vm7', '39f43ac2'), ('vm8', 'a0508de3'), ('vm5', 'b14ccd57'), 0x800,
   ('rm1v', 'd621fe96'), ('rm2v', 'b3981251'), ('gm1v', 'd44617e8'), ('gm2v', '0997d945'), ('bm1v', 'cc97c890'), ('bm2v', '2858cf5c')]),
 ('Meteors', 'meteors', 1, 1981, 'Amusement World', 'horizontal', DIPS + UNKNOWN, 0x2A,
  [('1hz1_2.1ab', '86de2a63'), ('2hz1_2.1cd', '7ef2c421'), ('3hz1_2.2ab', '6d631f33'), ('4hz1_2.2cd', '48cb5acc'), 0x800,
   ('6hz1_2.3cd', '39541265'), ('7hz1_2.4ab', 'e718e807'), ('mbv21_2.4cd', 'f805c3cd'), ('vms.10l', 'b14ccd57'), 0x800,
   ('rm1h1_2.6st', '409fef31'), ('rm2h1_2.7st', 'b3981251'), ('gm1h1_2.6pr', '0b85c282'), ('gm2h1_2.7pr', '0997d945'),
   ('bm1h1_2.6nm', 'f9501c8e'), ('bm2h1_2.7nm', '2858cf5c')]),
]

# of the whole ROM image
MD5 = {'spcforce': '87d74fd1f3d1c380d393e602a81d55b6', 'spcforc2': 'cee94a68642ae6dfa9d78f8aa082f9d0',
       'meteor': 'a4cec934fd421f3c04e7f4fb13539e92', 'meteors': 'e1fdb471323eac6efea827eb9220ee75'}

def mra(title, name, mod, year, maker, monitor, dips, default, roms):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    zips = name + '.zip' + ('' if name == 'spcforce' else '|spcforce.zip')
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', '\t<parent>spcforce</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>spaceforce</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', f'\t<rotation>{monitor}</rotation>',
         '\t<players>2 (alternating)</players>', '\t<joystick>2-way horizontal</joystick>',
         f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', f'\t<switches default="{default:02X}" base="0">']
    for n, bits, ids, vals in dips:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="{MD5[name]}">']
    x += [f'\t\t<part repeat="0x{r:X}">00</part>' if isinstance(r, int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in roms]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w', newline='\n').write(mra(*g))
    print(len(GAMES), 'files')
