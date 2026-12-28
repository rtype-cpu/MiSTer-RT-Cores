#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

CREDITS = 'A 1c/1cr B 2c/1cr,A 1c/3cr B 1c/6cr,A 1c/2cr B 1c/4cr,A 2c/1cr B 3c/1cr'
D_EQ = ('03', [('Cabinet', '0', 'Cocktail,Upright'), ('Buttons', '1', '2,3'), ('Lives', '2', '3,5'),
        ('Difficulty', '3', 'Normal,Hard'), ('Coinage', '4,5', CREDITS)])
D_BF = ('08', [('Game Time', '0,1', '1:30,1:00,2:00,3:00'), ('Difficulty', '2', 'Normal,Hard'), ('Demo Sounds', '3', 'Off,On'),
        ('Coinage', '4,5', '1c per player,A 1c/2cr B 1c/3cr,A 1c/1cr B 1c/4cr,3c per player')])
D_KY = ('08', [('Game Points', '0,1', '5000,4000,3000,7000'), ('Demo Sounds', '3', 'Off,On'),
        ('Coinage', '4,5', '1c per player,1c/3cr,1c for 2 players,2c per player')])

M3 = ('alpha-8303_44801b42.bin', '66adcb37')
M5 = ('alpha-8505_44801c57.bin', '1f5a1405')

# program: pairs (even, odd). sound: list. gfx: six 8 KB parts, two with the third plane and four with planes 1 and 0.
def cut(p2, a, b):          # the later boards have 16 KB parts: (name, crc, offset)
    return [p2 + (0,), p2 + (0x2000,), a + (0,), b + (0,), a + (0x2000,), b + (0x2000,)]

EQ_BG = [('eb5.7h', 'cbef7da5'), ('eb6.8h', '1e5e5475'), ('eb1.7f', '9a236583'), ('eb2.8f', 'f0fb6355'), ('eb3.10f', 'dbd0044b'), ('eb4.11f', 'f8f8e600')]
EQ_SP = [('es5.5h', 'd5b82e6a'), ('es6.4h', 'cb4f5da9'), ('es1.5f', 'cf81a2cd'), ('es2.4f', 'ae3111d8'), ('es3.2f', '3d44f815'), ('es4.1f', '16e6d18a')]
EQ_SN = [('ev1.1m', '43faaf2e'), ('ev2.1l', '09e6702d'), ('ev3.1k', '10ff140b'), ('ev4.1h', 'b7917264')]
EQ_PR = [('bprom.3a', '2fcdf217'), ('bprom.1a', 'd7e6cd1f'), ('bprom.2a', 'e3d106e8'), ('bprom.6b', '6294cddf')]
EQ_P2 = [('epr-ep6.12b', 'bbed3dcc', 'epr-ep2.12d', '0c1bc2e7'), ('epr-ep7.10b', 'a8f6b8aa', 'epr-ep3.10d', '5f2d059a')]
BF_BG = [('hb5vr.bin', '6d05e9f2'), ('hb6vr.bin', '016340ae'), ('hb1vr.bin', '4352d069'), ('hb2vr.bin', '24edfd7d'), ('hb3vr.bin', '4947114e'), ('hb4vr.bin', 'fa296cb3')]
BF_SP = [('hs5vr.bin', '48394389'), ('hs6vr.bin', '141409ec'), ('hs1vr.bin', '7c69b473'), ('hs2vr.bin', 'c3dc713f'), ('hs3vr.bin', '883f93fd'), ('hs4vr.bin', '578ace7b')]
BF_SN = [('hv1vr.bin', '2a8e6fcf'), ('hv2vr.bin', '026e1533'), ('hv3vr.bin', '51ee751c'), ('hv4vr.bin', '62c7a25b')]
BF_PR = [('24s10n.a3', 'e8a9d159'), ('24s10n.a1', '3956af86'), ('24s10n.a2', 'f50f8ec5'), ('24s10n.b6', '8835a069')]

# title, set, parent, game type, FRQ pot, year, maker, rotation, switches, program, sound, chip, characters, tiles, sprites, PROMs
GAMES = [
 ('Equites', 'equites', None, 0, 25, 1984, 'Alpha Denshi Co.', 'vertical (cw)', D_EQ,
  [('ep5', '00faa3eb', 'ep1', '6a4fe5f7'), *EQ_P2, ('ep8', 'd7ee48b0', 'ep4', 'b636e086')], EQ_SN, M3, ('ep9', '0325be11'), EQ_BG, EQ_SP, EQ_PR),
 ('Equites (Sega)', 'equitess', 'equites', 0, 25, 1984, 'Alpha Denshi Co. (Sega license)', 'vertical (cw)', D_EQ,
  [('epr-ep5.13b', 'c11f0759', 'epr-ep1.13d', 'c6edf1cd'), *EQ_P2, ('epr-ep8.9b', '4c78d60d', 'epr-ep4.9d', '956a06bd')], EQ_SN, M3, ('epr-ep0.3e', '3f5a81c3'), EQ_BG, EQ_SP, EQ_PR),
 ('Bull Fighter', 'bullfgtr', None, 1, 33, 1984, 'Alpha Denshi Co.', 'vertical (cw)', D_BF,
  [('hp5vr.bin', 'b49fa09f', 'hp1vr.bin', 'e5887586'), ('hp6vr.bin', '3dfadcf4', 'hp2vr.bin', '845bdf28'), ('hp7vr.bin', '665cc015', 'hp3vr.bin', 'd3a21f8a')],
  BF_SN, M3, ('h.bin', 'c6894c9a'), BF_BG, BF_SP, BF_PR),
 ('Bull Fighter (Sega)', 'bullfgtrs', 'bullfgtr', 1, 33, 1984, 'Alpha Denshi Co. (Sega license)', 'vertical (cw)', D_BF,
  [('m_b13.bin', 'c4adddce', 'm_d13.bin', '7c35dd4b'), ('m_b12.bin', 'd98390ef', 'm_d12.bin', '5d51be2b'), ('m_b10.bin', '9d84f678', 'm_d10.bin', '21875752')],
  BF_SN, M3, ('h.bin', 'c6894c9a'), BF_BG, BF_SP, BF_PR),
 ('The Koukou Yakyuu', 'kouyakyu', None, 0x11, 33, 1985, 'Alpha Denshi Co.', 'horizontal', D_KY,
  [('epr-6707.bin', '9cb2962e', 'epr-6704.bin', 'c7ac2292'), ('epr-6708.bin', 'f8863dc5', 'epr-6705.bin', '985327cb'), ('epr-6709.bin', 'f41cb58c', 'epr-6706.bin', '79e94cd2')],
  [('epr-6703.bin', 'fbff3a86'), ('epr-6702.bin', '27ddf031'), ('epr-6701.bin', '3c83588a'), ('epr-6700.bin', 'ee579266'), ('epr-6699.bin', '9bfa4a72'), ('epr-6698.bin', '7adfd1ff')],
  M5, ('epr-6710.bin', 'accda190'),
  [('epr-6695.bin', '22bea465'), ('epr-6694.bin', '51a7345e'), ('epr-6689.bin', '53bf7587'), ('epr-6688.bin', 'ceb76c5b'), ('epr-6687.bin', '9c1f49df'), ('epr-6686.bin', '3d9e516f')],
  [('epr-6696.bin', '0625f48e'), ('epr-6697.bin', 'f18afabe'), ('epr-6690.bin', 'a142a11d'), ('epr-6691.bin', 'b640568c'), ('epr-6692.bin', 'b91d8172'), ('epr-6693.bin', '874e3acc')],
  [('pr6627.bpr', '5ec5480d'), ('pr6629.bpr', '29c7a393'), ('pr6628.bpr', '8af247a4'), ('pr6630a.bpr', 'd6e202da')]),
 ('Gekisou (Japan)', 'gekisou', None, 2, 24, 1985, 'Eastern Corp.', 'vertical (cw)', None,
  [('2.15d', '3c057150', '1.15b', '945fd546'), ('4.14d', 'c7282391', '3.14b', '7c1cf4d0')], [('v1.1l', 'dc6af437'), ('v2.1h', 'cb12582e'), ('v3.1e', '0ab5e777')],
  M5, ('0.5c', '7e8bf4d1'), cut(('7.18r', 'a1918b6c'), ('5.16r', '88ef550a'), ('6.15r', '473e3fbf')), cut(('10.9r', '11d89c73'), ('8.8r', '2e0c392c'), ('9.6r', '56a03b08')),
  [('1b.bpr', '11a1c0aa'), ('4b.bpr', 'c7ebe52c'), ('2b.bpr', '4f5d4141'), ('2n.bpr', 'c7333120')]),
]
BIG = {'2.15d', '4.14d', 'v1.1l', 'v2.1h', 'v3.1e'}
size = lambda n: 0x4000 if n in BIG else 0x2000

for title, name, parent, kind, frq, year, maker, rot, dips, prog, snd, mcu, ch, bg, sp, pr in GAMES:
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>equites</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', f'\t<rotation>{rot}</rotation>', f'\t<players>{"2 (alternating)" if kind in (0, 2) else "2"}</players>',
         '\t<joystick>8-way</joystick>', '\t<num_buttons>3</num_buttons>',
         '\t<buttons names="Button 1,Button 2,Button 3,Start 1P,Start 2P,Coin,Service,Pause" default="A,B,X,Start,R,Select,Y,L"></buttons>', '']
    if dips:
        x.append(f'\t<switches default="{dips[0]}" base="0">')
        x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in dips[1]]
        x += ['\t</switches>', '']
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += [f'\t<rom index="1"><part>{kind:02X} {frq:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    n = 0
    def pad(to):
        global n
        if n < to: x.append(f'\t\t<part repeat="0x{to - n:X}">00</part>')
        assert n <= to; n = to
    x.append('\t\t<!-- program -->')
    for en, ec, on, oc in prog:
        x.append(f'\t\t<interleave output="16"><part name="{en}" crc="{ec}" map="01"/><part name="{on}" crc="{oc}" map="10"/></interleave>'); n += 2 * size(en)
    pad(0x10000); x.append('\t\t<!-- sound program -->')
    for f, c in snd: x.append(f'\t\t<part name="{f}" crc="{c}"/>'); n += size(f)
    pad(0x1C000); x.append('\t\t<!-- protection chip, characters, colours -->')
    x += [f'\t\t<part name="{mcu[0]}" crc="{mcu[1]}"/>', f'\t\t<part name="{ch[0]}" crc="{ch[1]}"/>']
    x += [f'\t\t<part name="{f}" crc="{c}"/>' for f, c in pr]; n = 0x1F400
    for base, parts, what in ((0x20000, bg, 'tiles'), (0x30000, sp, 'sprites')):
        pad(base); x.append(f'\t\t<!-- {what} -->')
        for i, p in enumerate(parts):
            if i == 2: pad(base + 0x8000)
            o = f' offset="0x{p[2]:X}" length="0x2000"' if len(p) == 3 else ''
            x.append(f'\t\t<part name="{p[0]}" crc="{p[1]}"{o}/>'); n += 0x2000
    pad(0x40000)
    x.append('\t</rom>')
    if kind == 2: x.append('\t<nvram index="4" size="4096"/>')
    x += ['</misterromdescription>', '']
    open(os.path.join(OUT, title + '.mra'), 'w').write('\n'.join(x))
print(len(GAMES), 'files')
