#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
# bit, name, settings from switch value 0 upwards
DIPS = [('0', 'Test Mode', 'On,Off'), ('1', 'Flip Screen', 'On,Off'), ('2', 'Demo Sounds', 'Off,On')]
BUTTONS = ('Button 1,Start 1P,Start 2P,Coin 1,Pause,Coin 2,Service Coin,Test,Tilt', 'A,Start,R,Select,L,X,-,-,-')
MCU = ('g3d0x0.134', '4ace10f9')
SOUND = [('gp310100.40', '6a0b1d12'), ('gp310000.41', '641062ef')]
SPRITES = ('gp320000.1', 'a0112827')
PICTURES = [('gp340000.123', 'a58a26b1'), ('gp340100.122', '746fe4a8'), ('gp340200.121', 'e9bc15c8'), ('gp340300.120', '59062eef')]
# program (even, odd), more pictures (even, odd), their size
SETS = [
 ('Gals Panic 3 (Euro)', 'galpani3', '', [('g3p0e0.u71', 'fa681118'), ('g3p1e0.u102', 'f1150f1b')], [('g3g0j0.101', 'fbb1e0dc'), ('g3g1j0.100', '18edb5f0')], 0x80000),
 ('Gals Panic 3 (Japan)', 'galpani3j', 'galpani3', [('g3p0j1.71', '52893326'), ('g3p1j1.102', '05f935b4')], [('g3g0j0.101', 'fbb1e0dc'), ('g3g1j0.100', '18edb5f0')], 0x80000),
 ('Gals Panic 3 (Korea)', 'galpani3k', 'galpani3', [('g3p0k0.71', '98147760'), ('g3p1k0.102', '27416b22')], [('g3g0k0.101', '23d895b0'), ('g3g1k0.100', '9b1eac6d')], 0x100000),
 ('Gals Panic 3 (Hong Kong)', 'galpani3hk', 'galpani3', [('gp3_hk.u71', 'b8fc7826'), ('gp3_hk.u102', '658f5fe8')], [('g3g0h0.101', 'dca3109a'), ('g3g1h0.100', '2ebe6ed0')], 0x80000),
]
def pair(p): return ['\t\t<interleave output="16">', f'\t\t\t<part name="{p[0][0]}" crc="{p[0][1]}" map="01"/>', f'\t\t\t<part name="{p[1][0]}" crc="{p[1][1]}" map="10"/>', '\t\t</interleave>']
def part(p): return [f'\t\t<part name="{p[0]}" crc="{p[1]}"/>']
def fill(n): return [f'\t\t<part repeat="0x{n:X}">00</part>'] if n else []
os.makedirs(OUT, exist_ok=True)
for name, setname, parent, prog, more, size in SETS:
    zips = f'{setname}.zip' + (f'|{parent}.zip' if parent else '')
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{setname}</setname>'] + ([f'\t<parent>{parent}</parent>'] if parent else [])
    x += ['\t<mameversion>0276</mameversion>', '\t<rbf>galspanic3</rbf>', '\t<year>1995</year>', '\t<manufacturer>Kaneko</manufacturer>',
     '\t<category>Puzzle / Adult</category>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (simultaneous)</players>', '\t<joystick>8-way</joystick>', '\t<num_buttons>1</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="FF" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{n}" ids="{i}"/>' for b, n, i in DIPS]
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += pair(prog) + part(MCU) + fill(0xE0000) + part(SOUND[0]) + part(SOUND[1]) + pair(more) + fill(0x100000 - size) + part(SPRITES)
    for p in PICTURES: x += part(p)
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '\t<nvram index="4" size="128"/>', '</misterromdescription>', '']))
