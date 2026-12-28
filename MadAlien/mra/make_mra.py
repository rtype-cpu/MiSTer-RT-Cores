#!/usr/bin/env python3
"""Writes the .mra files into ../releases.

  make_mra.py                the .mra files
  make_mra.py rom ZIP OUT    ROM images for the simulation
"""
import os, sys, zipfile, zlib
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'releases')

# File names, checksums and switches are those of MAME's madalien.cpp.
# In set 2 the road ROMs and the map are twice as large, only the first half is connected: (name, crc, length)
SND2 = [('m8-1.4de', '46162e7e', 1024), ('m9-1.3de', '4175f5c4', 1024)]
PRG2 = [4096, ('mk-6.c4', '90be68af', 2048), ('mj-6.4e', 'aba10cbb', 2048), ('m7-6.3f', 'c3af484c', 2048), ('m6-6.3hj', '78ca5a87', 2048),
        ('m5-6.3k', '070e81ea', 2048), ('m4-6.3l', '98225cb0', 2048), ('m3-6.4f', '52fea0fc', 2048), ('m2-6.4hj', 'dba6c4f6', 2048),
        ('m1-6.4k', '06991af6', 2048), ('m0-6.4l', '57752b47', 2048)]
HEAD, SHIFT, PROM2 = ('ma-.2bc', 'aab16446', 1024), ('mb-.5cd', 'cb801e49', 2048), ('prom.7e', 'e622396a', 32)
# A number is so many bytes of 00
GAMES = [
    ('Mad Alien (set 1)', 'madalien',
     [8192, ('m7.3f', '4d12f89d', 2048), ('m6.3hj', '1bc4a57b', 2048), ('m5.3k', '8db99572', 2048), ('m4.3l', 'fba671af', 2048),
      ('m3.4f', '1aad640d', 2048), ('m2.4hj', 'cbd533a0', 2048), ('m1.4k', 'ad654b1d', 2048), ('m0.4l', 'cf7aa787', 2048),
      ('m8.4de', 'cfd19dab', 1024), ('m9.3de', '48f30f24', 1024), HEAD, ('mf.4h', 'e9cba773', 1024),
      ('mc.3k', '2daadfb7', 1024), ('md.3l', '3ee1287a', 1024), ('me.3m', '45a5c201', 1024), 1024, SHIFT, ('mg.7e', '3395b31f', 32)]),
    ('Mad Alien (set 2)', 'madaliena',
     PRG2 + SND2 + [HEAD, ('mf.4h', '5c1e1602', 1024), ('mc.3k', '75072223', 1024), ('me.3l', '740f606d', 1024), ('md.3m', '7813dd11', 1024), 1024, SHIFT, PROM2]),
    ('Mad Alien (set 2, alt gfx)', 'madalienb',
     PRG2 + SND2 + [HEAD, ('mf-1.4h', '9b04c446', 1024), ('mc-1.3k', '2710c47e', 1024), ('me-1.3l', '7328a425', 1024), ('md-1.3m', 'b5329929', 1024), 1024, SHIFT, PROM2]),
]
DOUBLE = {'5c1e1602', '75072223', '740f606d', '7813dd11'}
DIPS = [('Cars', '0,1', '3,4,5,6'), ('Coinage', '2,3', '1 Coin/1 Play,1 Coin/2 Plays,2 Coins/1 Play,2 Coins/1 Play'),
        ('Bonus Car', '4,5', '3000,5000,7000,None'), ('Cabinet', '6', 'Upright,Cocktail')]

def mra(title, name, roms):
    x = ['<misterromdescription>', f'\t<name>{title}</name>', f'\t<setname>{name}</setname>', '\t<parent>madalien</parent>',
         '\t<mameversion>0276</mameversion>', '\t<rbf>madalien</rbf>', '\t<year>1980</year>', '\t<manufacturer>Data East Corporation</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>4-way</joystick>', '\t<num_buttons>1</num_buttons>',
         '\t<buttons names="Missile,Start 1P,Start 2P,Coin,Service,Pause" default="A,Start,R,Select,L,X"></buttons>', '',
         '\t<switches default="00" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for n, b, i in DIPS]
    zips = 'madalien.zip' if name == 'madalien' else f'{name}.zip|madalien.zip'
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    for r in roms:
        if isinstance(r, int): x.append(f'\t\t<part repeat="{r}">00</part>')
        else: x.append(f'\t\t<part name="{r[0]}" crc="{r[1]}"' + (f' length="{r[2]}"' if r[1] in DOUBLE else '') + '/>')
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if len(sys.argv) > 1:
    with zipfile.ZipFile(sys.argv[2]) as z:
        files = {f'{zlib.crc32(z.read(i)):08x}': z.read(i) for i in z.infolist() if not i.is_dir()}
    for t, n, r in GAMES:
        d = b''.join(bytes(p) if isinstance(p, int) else files[p[1]][:p[2]] for p in r)
        assert len(d) == 0x8820
        open(os.path.join(sys.argv[3], n + '.bin'), 'wb').write(d)
else:
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
