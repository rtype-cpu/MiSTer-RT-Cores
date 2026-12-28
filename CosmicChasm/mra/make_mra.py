#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file. make_mra.py cchasm.zip also checks them."""
import os,sys
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
# DIP switch: closed (on) = 0
DIPS = [
 ('Lives', '0', '5,3'),
 ('Bonus Life', '1,2', '100000,80000,60000,40000'),
 ('Difficulty', '3', 'Easy,Hard'),
 ('Bonus Frequency', '4', 'Once,Every'),
 ('Demo Sounds', '5', 'On,Off'),
 ('Coinage', '6', '2 Coins/1 Credit,1 Coin/1 Credit'),
 ('Service Mode', '7', 'On,Off'),
]
SET1 = [('chasm.u4', '19244f25'), ('chasm.u12', '5d702c7d'), ('chasm.u8', '56a7ce8a'), ('chasm.u16', '2e192db0'),
 ('chasm.u3', '9c71c600'), ('chasm.u11', 'a4eb59a5'), ('chasm.u7', '8308dd6e'), ('chasm.u15', '9d3abf97'),
 ('u2', '4e076ae7'), ('u10', 'cc9e19ca'), ('chasm.u6', 'a96525d2'), ('chasm.u14', '8e426628'),
 ('u1', '88b71027'), ('chasm.u9', 'd90c9773'), ('chasm.u5', 'e4a58b7d'), ('chasm.u13', '877e849c')]
SET2 = list(SET1); SET2[8] = ('chasm.u2', '008b26ef'); SET2[9] = ('chasm.u10', 'c2c532a3'); SET2[12] = ('chasm.u1', 'e02293f8')
SOUND = ('2732.bin', '715adc4a')
BUTTONS = ('Fire,Thrust,Shield,Start 1P,Start 2P,Coin 1,Pause,Coin 2,Coin 3,Service,Tilt', 'A,B,X,Start,R,Select,L')

e = lambda s: escape(str(s), {'"': '&quot;'})
os.makedirs(OUT, exist_ok=True)
for name, setn, zips, roms in (('Cosmic Chasm (set 1)', 'cchasm', 'cchasm.zip', SET1), ('Cosmic Chasm (set 2)', 'cchasm1', 'cchasm1.zip|cchasm.zip', SET2)):
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{setn}</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>CosmicChasm</rbf>', '\t<year>1983</year>', '\t<manufacturer>Cinematronics / GCE</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (alternating)</players>', '\t<joystick>dial</joystick>', '\t<special_controls>spinner</special_controls>', '\t<num_buttons>3</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="DF" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    for a, b in zip(roms[::2], roms[1::2]):
        x += ['\t\t<interleave output="16">', f'\t\t\t<part name="{a[0]}" crc="{a[1]}" map="01"/>', f'\t\t\t<part name="{b[0]}" crc="{b[1]}" map="10"/>', '\t\t</interleave>']
    x += [f'\t\t<part name="{SOUND[0]}" crc="{SOUND[1]}"/>']
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
    if len(sys.argv) > 1:
        import zipfile,hashlib
        z = zipfile.ZipFile(sys.argv[1]); by = {'%08x' % i.CRC: i for i in z.infolist()}; d = b''
        for a, b in zip(roms[::2], roms[1::2]): d += bytes(v for p in zip(z.read(by[a[1]]), z.read(by[b[1]])) for v in p)
        d += z.read(by[SOUND[1]]); print(setn, len(d), hashlib.md5(d).hexdigest())
        if len(sys.argv) > 2: open(os.path.join(sys.argv[2], setn + '.bin'), 'wb').write(d)
