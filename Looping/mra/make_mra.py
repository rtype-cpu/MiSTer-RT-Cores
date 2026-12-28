#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

LOOPING_DIPS = '''		<dip bits="0" name="Coin B" ids="2c/1cr,1c/1cr"/>
		<dip bits="1,3" name="Coin A" ids="1c/10cr,1c/1cr,1c/2cr,1c/3cr,1c/4cr,1c/5cr,1c/6cr,1c/7cr"/>
		<dip bits="5" name="Lives" ids="3,5"/>
		<dip bits="7" name="Cabinet" ids="Cocktail,Upright"/>'''
SKYBUMP_DIPS = LOOPING_DIPS.replace('<dip bits="5" name="Lives" ids="3,5"/>', '<dip bits="5,6" name="Lives" ids="Infinite,3,5" values="0,2,3"/>')

LOOP_GFX = [('loopaa8.bin', 'ef3284ac'), ('loopaa6.bin', 'c434c14c')]
A13, A11, C13 = ('loopa13.bin', '1de29f25'), ('loopa11.bin', '61c74c79'), ('loopc13.bin', 'ff9ac4ec')
VLI3, L056, VLI9 = ('vli3.5a', '1ac3ccdf'), ('l056-6.9a', '548afa52'), ('vli9-5.8a', '5d122f86')
COP, PROM = ('cop420-njd_n', 'd47fecec'), ('loopvp1.bin', '6a0c7d87')

# (title, set, maker, size of all program ROMs, program ROMs, sound c13, a13, a11, COP420, graphics, PROM, DIPs)
VG, VL = 'Video Games GmbH', 'Video Games GmbH (Venture Line license)'
GAMES = [
 ('Looping (Europe)', 'looping', VG, 0x7000, list(zip([f'loop55{i}.bin' for i in ('1', '2', '3', '4b', '5', '6', '7')],
   'd6bb6db6 bc32956d 5f8b9aed 381a9625 0ef4c922 3419a5d5 d430e287'.split())), C13),
 ('Looping (US, set 1)', 'loopingu', VL, 0x8000, [VLI3, ('vli1.2a', '97755fd4'), L056, VLI9], ('i-o.13c', '21e9350c')),
 ('Looping (US, set 2)', 'loopingua', VL, 0x8000, [VLI3, ('vli-4-3', 'f32cae2b'), ('vli-8-4', '611e1dbf'), L056, VLI9], ('i-o-v2.13c', '09765ebe')),
 ('Looping (US, set 3)', 'loopingub', VL, 0x7000, list(zip('lo12-1.2a lo12-2.4a vli-4-3.5a vli-2-4.7a lo56-5.8a lo56-6.9a vli-3-7.10a'.split(),
   '711873ed 7427edf2 f32cae2b ebf41af1 b377386d 2b85355f bd7a2106'.split())), C13),
 ('Looping (US, set 4)', 'loopinguc', VL, 0x7000, list(zip([f'lo40{i}.a{j}' for i, j in zip(range(1, 8), (2, 4, 5, 7, 8, 9, 10))],
   '55106ad6 f257b6da 984cfdd7 5c88d100 cf091131 601708bd 587f2320'.split())), C13),
 ('Sky Bumper', 'skybump', 'Venture Line', 0x8000, [('cpu.5a', 'dca38df0'), ('cpu.2a', '6bcc211a'), ('cpu.9a', 'c7a50797'), ('cpu.8a', 'a718c6f2')],
   ('snd.13c', '21e9350c')),
]

def part(p, extra=''):
    return f'		<part name="{p[0]}" crc="{p[1]}"{extra}/>'

for title, name, maker, size, prog, c13 in GAMES:
    sky = name == 'skybump'
    zips = 'skybump.zip' if sky else 'looping.zip' if name == 'looping' else f'{name}.zip|looping.zip'
    a13, a11 = (('snd.13a', A13[1]), ('snd.11a', A11[1])) if sky else (A13, A11)
    gfx = [('vid.8a', '459ccc55'), ('vid.6a', '12ebbe74')] if sky else LOOP_GFX
    cop = ('cop420', COP[1]) if sky else COP
    prom = ('vid.clr', PROM[1]) if sky else PROM
    rom = [part(p) for p in prog]
    if size < 0x8000:
        rom.append(f'		<part repeat="0x{0x8000 - size:X}">00</part>')
    # the second half of a 4K sound ROM in socket c13 is not used
    rom += [part(c13, ' offset="0" length="0x800"'), part(a13), '		<part repeat="0x1000">00</part>', part(a11),
            part(cop), '		<part repeat="0x400">00</part>'] + [part(p) for p in gfx] + [part(prom)]
    out = f'''<misterromdescription>
	<name>{title}</name>
	<setname>{name}</setname>
	<parent>{'skybump' if sky else 'looping'}</parent>
	<mameversion>0289</mameversion>
	<rbf>looping</rbf>
	<year>1982</year>
	<manufacturer>{maker}</manufacturer>
	<resolution>15kHz</resolution>
	<rotation>vertical (cw)</rotation>
	<flip>yes</flip>
	<players>2 (alternating)</players>
	<joystick>2-way (vertical)</joystick>
	<buttons names="Fire,Speed,Start 1P,Start 2P,Coin,Pause,Coin 2" default="A,B,Start,R,Select,L,X"></buttons>

	<switches default="D3" base="0">
{SKYBUMP_DIPS if sky else LOOPING_DIPS}
	</switches>

	<rom index="0" zip="{zips}" md5="none">
''' + '\n'.join(rom) + '\n	</rom>\n</misterromdescription>\n'
    with open(os.path.join(OUT, title + '.mra'), 'w', newline='\n') as f:
        f.write(out)
