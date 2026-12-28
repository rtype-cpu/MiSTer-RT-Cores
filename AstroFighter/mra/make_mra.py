#!/usr/bin/env python3
"""Writes the .mra files into ../releases.

  make_mra.py            the .mra files
  make_mra.py rom DIR OUT  ROM images for the simulation, from the zips in DIR
"""
import os, sys, zipfile, zlib
from xml.sax.saxutils import escape
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from games import GAMES

COINAGE = ('Coinage', '2,3', '1c/1cr,1c/2cr,2c/1cr', '0,1,2')
CAB = ('Cabinet', '8', 'Upright,Cocktail', None)
LIVES4 = ('Lives', '0,1', '3,4,5,6', None)
HARD = ('Difficulty', '6', 'Easy,Hard', None)
B5 = ('Bonus Life', '4,5', '5000,7000,10000,None', None)
SWITCHES = {
    'astrof':    [LIVES4, COINAGE, B5, HARD, CAB],
    'abattle':   [LIVES4, COINAGE, B5, HARD, CAB],
    'spfghmk2':  [('Lives', '1', '3,5', None), COINAGE, ('Free Credit', '4,5', '1500,2000,2500,3000', None), CAB],
    'spfghmk22': [('Difficulty', '0', 'Easy,Hard', None), ('Lives', '1', '3,5', None), COINAGE,
                  ('Free Credit', '4,5', '2000,3000,4000,5000', None), ('Kill Saucer after Invaders', '6', 'No,Yes', None), CAB],
    'tomahawk':  [LIVES4, COINAGE, B5, HARD, CAB],
    'tomahawk1': [LIVES4, COINAGE, ('Bonus Life', '4,5', '3000,5000,7000,None', None), CAB],
}
BOARD = {'astrof': 0, 'abattle': 0, 'spfghmk2': 1, 'tomahawk': 2}
PROT, TOGGLE, SCRAMBLED, ACTIVE_HIGH = 4, 8, 16, 32
# protection of the copies: how the program is scrambled, and how A004 answers
KIND = {'empty': 0, 'abattle': PROT | SCRAMBLED, 'asterion': PROT | SCRAMBLED, 'afire': PROT | TOGGLE | SCRAMBLED,
        'sstarbtl': PROT | SCRAMBLED, 'acombat3': PROT}
INVERT = bytes(255 - i for i in range(256))

def mod(g):
    m = BOARD[g[5]] | KIND[g[7]]
    return m | (ACTIVE_HIGH if g[5] == 'abattle' else 0)

def table(g):
    """(name, crc, offset, length) parts or bytes: what the program goes through"""
    if g[7] in ('afire', 'sstarbtl'): return INVERT
    if g[10] is None: return None
    name, size, crc = g[10]
    # Asterion: a 512 byte PROM whose A5 is unused
    return [(name, crc, i * 64, 32) for i in range(8)] if size == 512 else [(name, crc, 0, 256)]

def mra(g):
    name, title, year, maker, parent, board, sw, prot, prog, prom, _ = g
    e = lambda s: escape(str(s), {'"': '&quot;'})
    way = '4-way' if board == 'tomahawk' else '2-way'
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>astrofighter</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>',
         f'\t<joystick>{way}</joystick>', '\t<num_buttons>1</num_buttons>',
         '\t<buttons names="Fire,Start 1P,Start 2P,Coin,Service,Pause" default="A,Start,R,Select,L,X"></buttons>',
         '', '\t<switches default="00,00" base="0">']
    for n, bits, ids, vals in SWITCHES[sw]:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod(g):02X}</part></rom>', f'\t<rom index="0" zip="{e(zips)}" md5="none">']
    x.append(f'\t\t<part repeat="0x{prog[0][1] - 0xC000:X}">FF</part>')
    x += [f'\t\t<part name="{e(n)}" crc="{c}"/>' for n, _, c in prog]
    t = table(g)
    if t is None: x.append('\t\t<part repeat="0x100">00</part>')
    elif isinstance(t, bytes): x += ['\t\t<part>', *('\t\t\t' + t[i:i + 16].hex(' ').upper() for i in range(0, 256, 16)), '\t\t</part>']
    else: x += [f'\t\t<part name="{e(n)}" crc="{c}" offset="0x{o:X}" length="0x{l:X}"/>' for n, c, o, l in t]
    x.append(f'\t\t<part name="{e(prom[0])}" crc="{prom[2]}" offset="0x0" length="0x20"/>')
    x += ['\t</rom>', '</misterromdescription>', '']
    return '\n'.join(x)

def image(g, files):
    b = bytearray(b'\xFF' * (g[8][0][1] - 0xC000))
    for _, addr, crc in g[8]:
        assert len(b) == addr - 0xC000, g[0]
        b += files[crc]
    assert len(b) == 0x4000, g[0]
    t = table(g)
    if t is None: b += bytes(256)
    elif isinstance(t, bytes): b += t
    else:
        for _, crc, o, l in t: b += files[crc][o:o + l]
    return bytes(b + files[g[9][2]][:32])

if len(sys.argv) > 1 and sys.argv[1] == 'rom':
    files = {}
    for z in os.listdir(sys.argv[2]):
        if z.endswith('.zip'):
            with zipfile.ZipFile(os.path.join(sys.argv[2], z)) as f:
                for i in f.infolist():
                    if not i.is_dir():
                        d = f.read(i); files[f'{zlib.crc32(d):08x}'] = d
    os.makedirs(sys.argv[3], exist_ok=True)
    for g in GAMES:
        open(os.path.join(sys.argv[3], g[0] + '.bin'), 'wb').write(image(g, files))
        print(g[0], mod(g))
else:
    out = os.path.join(HERE, '..', 'releases'); os.makedirs(out, exist_ok=True)
    for g in GAMES:
        open(os.path.join(out, g[1].replace(':', ' -').replace('/', ' ') + '.mra'), 'w').write(mra(g))
    print(len(GAMES), 'files')
