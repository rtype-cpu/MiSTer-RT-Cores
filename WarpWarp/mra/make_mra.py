#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

CAB_BW = ('Cabinet', '0', 'Upright,Cocktail', None)
CAB_COL = ('Cabinet', '8', 'Cocktail,Upright', None)
COIN_A = '1c/1cr,1c/2cr,2c/1cr,Free Play'
GEEBEE = ('00,FF', [CAB_BW, ('Lives', '1', '3,5', None), ('Coinage', '2,3', COIN_A, None),
    ('Replay (3 / 5 lives)', '4,5', 'None,40k 80k / 60k 120k,70k 140k / 100k 200k,100k 200k / 150k 300k', None)])
GEEBEEB = ('00,FF', GEEBEE[1][:3] + [('Replay (3 / 5 lives)', '4,5', 'None,40k / 60k,70k / 100k,100k / 150k', None)])
COIN_B = ('Coinage', '4,5', 'Free Play,1c/1cr,1c/2cr,2c/1cr', None)
NAVARONE = ('00,FF', [CAB_BW, ('Lives', '1', '2,3', None),
    ('Bonus Life (2 / 3 lives)', '2,3', 'None,5000 / 6000,6000 / 7000,7000 / 8000', None), COIN_B])
KAITEIN = ('00,FF', [('Lives', '0,1', '2,3,4,5', None), ('Bonus Life', '2,3', 'None,2000,4000,6000', None), COIN_B])
KAITEI = ('00,FF', [('Cabinet', '0', 'Cocktail,Upright', None), ('Lives', '1,2', '7,6,5,4', None),
    ('Bonus Life', '3,4', '10000,8000,6000,4000', None)])
SOS = ('00,FF', [CAB_BW, ('Lives', '1,2', '2,3,4,5', None), ('Coinage', '3,4', 'Free Play,1c/1cr,1c/2cr,2c/1cr', None),
    ('Nudity', '5', 'Off,On', None)])
COIN_C = ('Coinage', '0,1', 'Free Play,1c/2cr,2c/1cr,1c/1cr', None)
LIVES_C = ('Lives', '2,3', '3,4,5', '0,1,3')
BOMBBEE = ('00,FF', [CAB_COL, COIN_C, LIVES_C, ('Replay', '5,7', '50000,60000,70000,80000,100000,120000,150000,None', None)])
CUTIEQ = ('00,FF', [CAB_COL, COIN_C, LIVES_C, ('Bonus Life', '5,7', '50000,60000,80000,100000,120000,150000,200000,None', None)])
WW = [CAB_COL, ('Coinage', '0,1', 'Free Play,1c/1cr,1c/2cr,2c/1cr', None), ('Lives', '2,3', '2,3,4,5', None),
    ('Bonus Life (2-4 / 5 lives)', '4,5', '8k 30k 30k+ / 30k,10k 40k 40k+ / 40k,15k 60k 60k+ / 60k,None', None),
    ('Demo Sounds', '6', 'On,Off', None)]
WARPWARP = ('00,FF', WW + [('Level Selection (cheat)', '7', 'On,Off', None)])
WARPWARPR = ('00,FF', WW + [('High Score Initials', '7', 'Yes,No', None)])

# default DIP byte: same defaults as the documented factory settings
def d(sw, value): return (f'{value:02X},FF', sw[1])

GB_ROM = [('132', '23252fc7'), ('133', '0bc4d4ca'), ('134', '7899b4c1'), ('135', '0b6e6fcb')]
R = [('g-09601.2r', '916ffa35'), ('g-09602.2m', '398bb87b'), ('g-09603.1p', '6b962fc4')]
K7 = ('kaitei_7.1k', '32f70d48')
# title, set, parent, mod, year, maker, switches, players' control, program parts, program size, character parts
GAMES = [
 ('Gee Bee (Japan)', 'geebee', None, 0, 1978, 'Namco', d(GEEBEE, 0x10), 'paddle', [('geebee.1k', '8a5577e0')], 0x1000, [('geebee.3a', 'f257b21b')] * 2),
 ('Gee Bee (UK)', 'geebeea', 'geebee', 8, 1978, 'Namco (Alca license)', d(GEEBEEB, 0x10), 'paddle', GB_ROM, 0x1000, [('a_136', 'bd01437d')] * 2),
 ('Gee Bee (Europe)', 'geebeeb', 'geebee', 8, 1978, 'Namco (F.lli Bertolino license)', d(GEEBEEB, 0x10), 'paddle', [('1.1m', '23252fc7'), ('2.1p', '0bc4d4ca'), ('3.1s', '7899b4c1'), ('4.1t', '0b6e6fcb')], 0x1000, [('geebee.3a', 'f257b21b')] * 2),
 ('Gee Bee (US)', 'geebeeg', 'geebee', 0, 1978, 'Namco (Gremlin license)', d(GEEBEE, 0x10), 'paddle', [('geebee.1k', '8a5577e0')], 0x1000, [('geebeeg.3a', 'a45932ba')] * 2),
 ('Navarone', 'navarone', None, 1, 1980, 'Namco', d(NAVARONE, 0x16), '2-way', [('navarone.p1', '5a32016b'), ('navarone.p2', 'b1c86fe3')], 0x1000, [('navarone.chr', 'b26c6170')]),
 ('Kaitei Takara Sagashi (Namco license)', 'kaitein', 'kaitei', 2, 1980, "K'K-Tokki (Namco license)", d(KAITEIN, 0x15), '2-way', [('kaitein.p1', 'd88e10ae'), ('kaitein.p2', 'aa9b5763')], 0x1000, [('kaitein.chr', '3125af4d')]),
 ('Kaitei Takara Sagashi', 'kaitei', None, 6, 1980, "K'K-Tokki", d(KAITEI, 0x3f), '2-way', [K7, K7, ('kaitei_1.1m', '9a7ab3b9'), ('kaitei_2.1p', '5eeb0fff'), ('kaitei_3.1s', '5dff4df7'), ('kaitei_4.1t', 'e5f303d6')], 0x2000, [('kaitei_5.bin', '60fdb795'), ('kaitei_6.bin', '21399ace')]),
 ('SOS', 'sos', None, 3, 1979, "K'K-Tokki (Namco license)", d(SOS, 0x2a), '2-way', [('sos.p1', 'f70bdafb'), ('sos.p2', '58e9c480')], 0x1000, [('sos.chr', '66f983e4')]),
 ('Bomb Bee', 'bombbee', None, 4, 1979, 'Namco', d(BOMBBEE, 0x13), 'paddle', [('tmm333.2k', 'a442f22b'), ('tmm333.1k', '81f805b3')], 0x2000, [('tmm334.4c', '5f37d569')]),
 ('Cutie Q', 'cutieq', None, 4, 1979, 'Namco', d(CUTIEQ, 0x13), 'paddle', [('cutieq.1k', '6486cdca')], 0x2000, [('cutieq.4c', '0e1618c9')]),
 ('Warp & Warp', 'warpwarp', None, 5, 1981, 'Namco', d(WARPWARP, 0x85), '4-way', [('ww1_prg1.s10', 'f5262f38'), ('ww1_prg2.s8', 'de8355dd'), ('ww1_prg3.s4', 'bdd1dec5')], 0x3000, [('ww1_chg1.s12', '380994c8')]),
 ('Warp Warp (Rock-Ola set 1)', 'warpwarpr', 'warpwarp', 5, 1981, 'Namco (Rock-Ola license)', d(WARPWARPR, 0x05), '4-way', R + [('g-09613.1t', '60a67e76')], 0x3800, [('g-9611.4c', '00e6a326')]),
 ('Warp Warp (Rock-Ola set 2)', 'warpwarpr2', 'warpwarp', 5, 1981, 'Namco (Rock-Ola license)', d(WARPWARPR, 0x05), '4-way', R + [('g-09612.1t', 'b91e9e79')], 0x3800, [('g-9611.4c', '00e6a326')]),
]

for title, name, parent, mod, year, maker, (default, dips), control, prog, size, chars in GAMES:
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>warpwarp</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>',
         f'\t<joystick>{control}</joystick>', '\t<num_buttons>1</num_buttons>',
         '\t<buttons names="Button,Start 1P,Start 2P,Coin,Service,Pause,Coin 2" default="A,Start,R,Select,-,-,-"></buttons>' if control == 'paddle' else
         '\t<buttons names="Button,Start 1P,Start 2P,Coin,Service,Pause" default="A,Start,R,Select,-,-"></buttons>',
         '', f'\t<switches default="{default}" base="0">']
    for n, bits, ids, vals in dips:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{mod:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in prog]
    if size < 0x4000: x.append(f'\t\t<part repeat="0x{0x4000 - size:X}">FF</part>')
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in chars]
    x += ['\t</rom>', '</misterromdescription>', '']
    open(os.path.join(OUT, title.replace(' / ', ' ') + '.mra'), 'w', newline='\n').write('\n'.join(x))
print(len(GAMES), 'files')
