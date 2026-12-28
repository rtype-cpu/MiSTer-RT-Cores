#!/usr/bin/env python3
"""Writes the .mra file into ../releases (names, checksums and switches as in
MAME's divebomb.cpp). With a ROM zip and an output file it writes the ROM image
for the simulation instead:   make_mra.py image divebomb.zip divebomb.rom"""
import os, sys, zipfile

# (file, crc, size); a tuple of files is interleaved byte by byte; an int is filled with 00
PARTS = [
    ('u1.27512', '99af1e18', 0x10000), ('u2.27512', '99c8d516', 0x10000), ('u3.27512', '5ab4af3c', 0x10000), 0x10000,
    ('u5.27512', '6726d022', 0x10000), ('u6.27512', '756b8a12', 0x10000), ('u7.27512', '01c07d84', 0x10000), ('u8.27512', '5b9e7caa', 0x10000),
    [('u15.27c100', 'ccba7fa0', 0x20000), ('u16.27c100', '16891fef', 0x20000), ('u17.27c100', 'f4cbc97f', 0x20000), ('u18.27c100', '91ab9d89', 0x20000)],
    ('u9.27512', 'c842f831', 0x10000), ('u10.27512', 'c77f3574', 0x10000), ('u11.27512', '8d46be7d', 0x10000), 0x10000,
    ('u20.27256', '89a30c82', 0x8000), ('u21.27256', '3896d3f6', 0x8000), ('u19.27256', '16e26fb9', 0x8000),
    [('u22.27256', 'f816f9c5', 0x8000), ('u23.27256', 'd2600570', 0x8000)],
    ('u29.mb7122.bin', '8b3d60d2', 0x400), ('u30.mb7122.bin', '0aeb1a88', 0x400), ('u31.mb7122.bin', '75cf5f3d', 0x400),
    ('u34.mb7122.bin', 'e0e2d93b', 0x400), ('u33.mb7122.bin', '4df75f4f', 0x400), ('u32.mb7122.bin', 'e2e4b443', 0x400),
    ('u37.mb7122.bin', '55c17465', 0x400), ('u36.mb7122.bin', '0c1ecdb5', 0x400), ('u35.mb7122.bin', 'e890259d', 0x400),
    ('u83.mb7114.bin', 'd216110d', 0x100), ('u82.mb7114.bin', '52637774', 0x100), ('u81.mb7114.bin', 'c59b0857', 0x100),
]
SIZE = 0x16A700
# coins and credits for the switch values 0 to 15, from the program's table (fg CPU, 03C3)
COINS = 'Free Play,4C 3C,4C 1C,3C 4C,3C 2C,3C 1C,2C 5C,2C 3C,2C 1C,1C 7C,1C 6C,1C 5C,1C 4C,1C 3C,1C 2C,1C 1C'

def image(path, out):
    files = {f'{i.CRC:08x}': zipfile.ZipFile(path).read(i) for i in zipfile.ZipFile(path).infolist()}
    rom = b''
    for p in PARTS:
        if isinstance(p, int): rom += bytes(p)
        elif isinstance(p, list): rom += bytes(b for t in zip(*(files[c] for _, c, _ in p)) for b in t)
        else: rom += files[p[1]]
    assert len(rom) == SIZE, hex(len(rom))
    open(out, 'wb').write(rom)

def mra():
    x = ['<misterromdescription>', '\t<name>Kyuukoukabakugekitai - Dive Bomber Squad (Japan, prototype)</name>', '\t<setname>divebomb</setname>',
         '\t<mameversion>0276</mameversion>', '\t<rbf>divebomber</rbf>', '\t<year>1989</year>', '\t<manufacturer>Konami</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (ccw)</rotation>', '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>',
         '\t<num_buttons>3</num_buttons>',
         '\t<buttons names="Button 1,Button 2,Button 3,Start 1P,Start 2P,Coin,Service,Pause" default="A,B,X,Start,Select,R,Y,L"></buttons>', '',
         '\t<!-- The board has four banks, the game reads the first two. MAME calls the coin switches unknown; they were tested in MAME. -->',
         '\t<switches default="FF,02,FF,FF" base="0">',
         f'\t\t<dip bits="0,3" name="Coinage" ids="{COINS}"/>',
         f'\t\t<dip bits="4,7" name="Coinage 2 (no effect)" ids="{COINS}"/>',
         '\t\t<dip bits="8,9" name="Lives" ids="9,7,5,3"/>',
         '\t\t<dip bits="10" name="Cabinet" ids="Upright,Cocktail"/>',
         *[f'\t\t<dip bits="{b + 8}" name="Unknown SW2:{b + 1}" ids="On,Off"/>' for b in range(3, 8)],
         '\t</switches>', '', '\t<rom index="0" zip="divebomb.zip" md5="none">']
    for p in PARTS:
        if isinstance(p, int): x.append(f'\t\t<part repeat="0x{p:X}">00</part>')
        elif isinstance(p, list):
            n = len(p); x.append(f'\t\t<interleave output="{n * 8}">')
            x += [f'\t\t\t<part name="{f}" crc="{c}" map="{"0" * (n - 1 - i)}1{"0" * i}"/>' for i, (f, c, _) in enumerate(p)]
            x.append('\t\t</interleave>')
        else: x.append(f'\t\t<part name="{p[0]}" crc="{p[1]}"/>')
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if len(sys.argv) == 4 and sys.argv[1] == 'image':
    image(sys.argv[2], sys.argv[3])
else:
    d = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases'); os.makedirs(d, exist_ok=True)
    open(os.path.join(d, 'Kyuukoukabakugekitai - Dive Bomber Squad (Japan, prototype).mra'), 'w', newline='\n').write(mra())
