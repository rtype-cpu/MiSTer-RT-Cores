#!/usr/bin/env python3
"""Writes the .mra files into ../releases.

  make_mra.py                the .mra files
  make_mra.py rom ZIP OUT    ROM images for the simulation
"""
import os, sys, zipfile, zlib
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'releases')

# File names, checksums and switches are those of the BSD-3-Clause driver progolf.cpp
SAME = [('g6-m.1b', '0c6fadf5'), ('g7-m.7a', '16b42975'), ('g8-m.9a', 'cf3f35da'), ('g9-m.10a', '7712e248'),
        ('gcm.a14', '8259e7db'), ('gbm.k4', '1ea3319f'), ('gam.k11', 'b9665de3')]
GAMES = [
    ('18 Holes Pro Golf (set 1)', 'progolf', 0,
     [('g4-m.2a', '8f06ebc0'), ('g3-m.4a', '8101b231'), ('g2-m.6a', 'a4a0d8dc'), ('g1-m.8a', '749032eb'), ('g0-m.9a', '8f8b1e8e')]),
    ('18 Holes Pro Golf (set 2)', 'progolfa', 1,
     [('g4-m.a3', '015a08d9'), ('g3-m.a4', 'c1339da5'), ('g2-m.a6', 'fafec36e'), ('g1-m.8a', '749032eb'), ('g0-m.a9', 'a03c533f')]),
]
# bits 0-7 DSW1, 8-15 DSW2
DIPS = [('Coin A', '2,3', '1c/1cr,1c/2cr,1c/3cr or 6cr,2c/1cr'), ('Coin B', '0,1', '1c/1cr,1c/2cr,1c/3cr or 6cr,2c/1cr'),
        ('Third Coinage', '14', '1c/3cr,1c/6cr'), ('Coins 1c/3cr and 1c/8cr', '13', 'Off,On'),
        ('Cabinet', '4', 'Cocktail,Upright'), ('Lives', '8', '1,2'), ('Bonus Life', '9,10', '10000,30000,50000,None'),
        ('Difficulty', '11', 'Easy,Hard'), ('Display Strength and Position', '12', 'Yes,No'), ('Service Mode', '7', 'Off,On')]

def mra(title, name, mod, roms):
    x = ['<misterromdescription>', f'\t<name>{title}</name>', f'\t<setname>{name}</setname>', '\t<parent>progolf</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>progolf</rbf>', '\t<year>1981</year>', '\t<manufacturer>Data East Corporation</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>4-way</joystick>', '\t<num_buttons>1</num_buttons>',
         '\t<buttons names="Shot,Start 1P,Start 2P,Coin 1,Coin 2,Service,Pause" default="A,Start,R,Select,Y,L,X"></buttons>', '',
         '\t<switches default="10,00" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
    zips = 'progolf.zip' if name == 'progolf' else f'{name}.zip|progolf.zip'
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in roms + SAME]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if len(sys.argv) > 1:
    with zipfile.ZipFile(sys.argv[2]) as z:
        files = {f'{zlib.crc32(z.read(i)):08x}': z.read(i) for i in z.infolist() if not i.is_dir()}
    for g in GAMES: open(os.path.join(sys.argv[3], g[1] + '.bin'), 'wb').write(b''.join(files[c] for _, c in g[3] + SAME))
else:
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
