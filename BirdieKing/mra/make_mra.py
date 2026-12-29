#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COIN = '1c/1cr,1c/2cr,1c/3cr,1c/4cr,1c/5cr,1c/6cr,1c/7cr,1c/8cr,2c/1cr,3c/1cr,4c/1cr,5c/1cr,6c/1cr,7c/1cr,8c/1cr,9c/1cr'
# name and value together at most 26 characters: MiSTer's menu writes " name:value" in a line of 28
DIPS = [
    ('Holes: Par to -3', '0', '0-1-2-3,1-2-3-4', None),      # par, birdie, eagle, double eagle; at 7422 (2) and 359F (3)
    ('Holes for Hole-in-One', '1', '3,9', None),
    ('Free Play', '2', 'On,Off', None),
    ('Holes Per Play', '3,4', '3,4,5,9', '3,1,2,0'),
    ('Self Test', '5', 'On,Off', None),
    ('Flip Screen', '6', 'On,Off', None),
    ('Cabinet', '7', 'Upright,Cocktail', None),
    ('Coin 1', '8,11', COIN, None),
    ('Coin 2', '12,15', COIN, None),
    ('Crow', '16', 'Off,On', None),
    ('Crow Flight Pattern', '17,18', '1,2,3,4', None),
    ('Coin Display', '20', 'Off,On', None),
    ('Year Display', '21', 'Off,On', None),
    ('Check', '22', 'Check,Normal', None),
    ('Coin System', '23', '1 Way,2 Way', None),
]
# The first game moves its switches around at 181D, and uses them in another way than MAME's list for it says:
# crow at 2F2A, holes awarded at 2AB6. Its bit 2 (MAME: Free Play) does nothing.
DIPS1 = {
    '0': ('Crow, one hole', '0', '4,3', None),
    '1': ('Crow, other holes', '1', '6 and 8,1 and 8', None),
    '2': [],
    '16': ('Holes for Par', '16', '0,1', None),
    '17,18': ('Holes for Birdie', '17', '1,2', None),
    '20': ('Holes for Eagle', '18', '2,3', None),
    '21': ('Holes for Double Eagle', '19', '3,4', None),
    '22': ('Holes for Hole-in-One', '20', '3,9', None),
    '23': [('Year Display', '21', 'Off,On', None), ('Check', '22', 'Check,Normal', None), ('Coin System', '23', '1 Way,2 Way', None)],
}
# The third game uses two switches that MAME calls unused: message for 3 under par (650B), and holes for a ball near the pin on the
# bonus hole (6DC5, 6E14): 4-3-2-1 for a distance of 0 / 1-2 / 3-4 / 5-6, or 3-2-1 for 0-3 / 4-6 / 7-10
DIPS3 = {
    '5': ('3 Under Par Text', '5', 'DBL.EAGLE,ALBATROSS', None),
    '20': [('Bonus Hole Prize', '19', '4-3-2-1,3-2-1', None), ('Coin Display', '20', 'Off,On', None)],
}
def dips(mod):
    for d in DIPS:
        if mod == 1:
            if d[0] != 'Self Test': yield d
        else:
            r = (DIPS3 if mod else DIPS1).get(d[1], d)
            yield from r if isinstance(r, list) else [r]
P = lambda s: [tuple(x.split(':')) for x in s.split()]
# title, set, mod, year, rotation, (size of the region in the ROM image, parts as name:crc:size)
GAMES = [
    ('Birdie King', 'bking', 0, 1982, 'ccw', [
        (0x8000, P('dm_11.f13:d84fe4f7:1000 dm_12.f11:e065bbe6:1000 dm_13.f10:aac7cddd:1000 dm_14.f8:1179d074:1000 dm_15.f7:fda31475:1000 dm_16.f5:b6c3c3ed:1000')),
        (0x3000, P('dm_17.f4:54840bc3:1000 dm_18.d4:2abadd42:1000')),
        (0x1000, P('')),
        (0x6000, P('dm_10.a5:fe96dd67:1000 dm_09.a7:80c675d7:1000 dm_08.a8:d9bd6b60:1000 dm_07.a10:65f7a0e4:1000 dm_06.a11:00fdbafc:1000 dm_05.a13:3e4fe925:1000')),
        (0x800, P('dm_01.e10:e5663f0b:800')),
        (0x800, P('dm_02.e7:fc9cec31:800')),
        (0x800, P('dm_02.e9:fc9cec31:800')),
        (0x800, P('')),
        (0x200, P('dm_03.d1:61b7a9ff:200')),
        (0x20, P('dm04.c2:4cb5bd32:20')),
    ]),
    ('Birdie King 2', 'bking2', 1, 1983, 'cw', [
        (0x8000, P('ad6_01.13f:078ada3f:1000 ad6_02.11f:c37d110a:1000 ad6_03.10f:2ba5c681:1000 ad6_04.8f:8fad54e8:1000 ad6_05.7f:b4de6b58:1000 ad6_06.5f:9ac43b87:1000 ad6_07.4f:b3ed40b7:1000 ad6_08.2f:8fddb2e8:1000')),
        (0x3000, P('ad6_15.4f:f045d0fe:1000 ad6_16.4d:92d50410:1000')),
        (0x1000, P('')),
        (0x6000, P('ad6_14.5a:52636a94:1000 ad6_13.7a:6b9e0564:1000 ad6_12.8a:c6d685d9:1000 ad6_11.10a:2b949987:1000 ad6_10.11a:eb96f948:1000 ad6_09.13a:595e3dd4:1000')),
        (0x800, P('dm_01.e10:e5663f0b:800')),
        (0x800, P('dm_02.e7:fc9cec31:800')),
        (0x800, P('dm_02.e9:fc9cec31:800')),
        (0x800, P('')),
        (0x200, P('dm_03.2d:61b7a9ff:200')),
        (0x20, P('dm_04.2c:4cb5bd32:20')),
    ]),
    ('Birdie King 3', 'bking3', 2, 1984, 'cw', [
        (0x8000, P('a24-04.13f:a0c319a6:1000 a24-05.11f:fedc9b4a:1000 a24-06.10f:6a116ebf:1000 a24-07.8f:75a74d2d:1000 a24-08.7f:9fe07cf9:1000 a24-09.5f:51545ced:1000 a24-10.4f:a86b3e62:1000 a24-11.2f:b39db430:1000')),
        (0x3000, P('a24-18.4f:fa3bfa98:1000 a24-19.4d:817f9c2a:1000 a24-20.4b:0e9e16d6:1000')),
        (0x1000, P('a24-21.25:3106fcac:1000')),
        (0x6000, P('a24-12.5a:c5fe4817:1000 a24-13.7a:728bac57:1000 a24-14.8a:63cd0009:1000 a24-15.10a:590275d0:1000 a24-16.11a:728d069e:1000 a24-17.13a:4c04c4f2:1000')),
        (0x800, P('a24-02.10e:8560da46:800')),
        (0x800, P('a24-01.7e:369c01e1:800')),
        (0x800, P('a24-01.9e:369c01e1:800')),
        (0x800, P('a24_22.ic17:27c497d5:800')),
        (0x200, P('a24_03.2d:599a6cbe:200')),
        (0x20, P('82s123.2c:4cb5bd32:20')),
    ]),
]


def line(n, c): return f'\t\t<part name="{n}" crc="{c}"/>'
for title, name, mod, year, rotation, regions in GAMES:
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>birdieking</rbf>', f'\t<year>{year}</year>', '\t<manufacturer>Taito Corporation</manufacturer>',
         '\t<resolution>15kHz</resolution>', f'\t<rotation>vertical ({rotation})</rotation>', '\t<flip>yes</flip>', '\t<players>2 (alternating)</players>',
         '\t<joystick>trackball</joystick>', '\t<num_buttons>0</num_buttons>',
         '\t<buttons names="Start 1P,Start 2P,Coin,Service,Tilt,Pause,Coin 2" default="Start,R,Select,-,-,-,-"></buttons>',
         '', '\t<switches default="7E,00,7B" base="0">']
    for n, bits, ids, vals in dips(mod):
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{name}.zip" md5="none">']
    for size, parts in regions:
        have = 0
        for n, c, s in parts: x.append(line(n, c)); have += int(s, 16)
        if have < size: x.append(f'\t\t<part repeat="0x{size - have:X}">FF</part>')
    x += ['\t</rom>', '</misterromdescription>', '']
    open(os.path.join(OUT, title + '.mra'), 'w', newline='\n').write('\n'.join(x))
print(len(GAMES), 'files')
