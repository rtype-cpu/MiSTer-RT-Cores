#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
FF = lambda n: ('FF', n)            # empty sockets

# bits 0-7 switch block 1, 8-15 switch block 2
def spare(names): return [(n, str(b), 'On,Off', None) for b, n in names]
HIME = [('Demo Sounds', '0', 'On,Off', None), ('Cabinet', '3', 'Cocktail,Upright', None), ('Flip Screen', '6', 'On,Off', None),
    ('Service Mode', '7', 'On,Off', None)] + spare([(b, f'Unknown 1-{b + 1}') for b in (1, 2, 4, 5)] + [(b + 8, f'Unknown 2-{b + 1}') for b in range(8)])
ANDP = [('Lives', '2,3', '1,2,3,4', '2,3,1,0'), ('Coinage', '8,10', '4c/1cr,3c/1cr,2c/1cr,2c/3cr,1c/1cr,1c/2cr,1c/3cr,1c/4cr', '0,1,2,3,7,6,5,4'),
    ('Allow Continue', '6', 'No,Yes', None), ('Demo Sounds', '7', 'Off,On', None), ('Cabinet', '0', 'Upright,Cocktail', None)] + \
    spare([(b, f'Unknown 1-{b + 1}') for b in (1, 4, 5)] + [(b + 8, f'Unknown 2-{b + 1}') for b in range(3, 8)])
ANDO = [('Lives', '2,3', '1,2,3,4', '3,1,2,0'), ('Coinage', '8,10', '6c/1cr,5c/1cr,4c/1cr,1c/1cr,1c/2cr,1c/3cr,1c/4cr', '0,1,2,4,5,6,7')] + \
    spare([(b, f'Unknown 1-{b + 1}') for b in (0, 1, 4, 5, 6, 7)] + [(b + 8, f'Unknown 2-{b + 1}') for b in range(3, 8)])
A5, B5 = ('andr5.bin', '0a0b44c0'), ('mitsubishi__ad-5__m5l27512k.toppcb.f5', '4c72a930')
AS = [('andr6.bin', '122b7dd1'), ('andr7.bin', 'fc0f9234')]
BS = [('mitsubishi__ad-6__m5l27512k.botpcb.def9', '5e42984e'), ('mitsubishi__ad-7__m5l27512k.botpcb.bc9', '611ff400')]
GAMES = [
 ('Himeshikibu (Japan)', 'himesiki', None, 'Hi-Soft', '1989', 'FE,FF', HIME,
  [('1.1k', 'fb4604b3'), ('2.1g', '0c30ded1'), FF(0x8000), ('5.6n', 'b1214ac7'), ('3.5f', '73843e60'), ('4.5d', '443a3164'),
   ('13.9e', '43102682'), ('12.9c', '19c8f9f4'), ('15.8e', '2630d394'), ('14.8c', '8103a207'),
   ('6.1a', '14989c22'), ('7.1c', 'cec56e16'), ('8.2a', '44ba127e'), ('9.2c', '0dda724a'), ('10.4a', '0adda8d1'), ('11.4c', 'aa032946')]),
 ('Android (prototype, later build)', 'androidp', None, 'Nasco', '1987', 'F6,FF', ANDP,
  [('andr1.bin', 'fff04130'), ('andr3.bin', '112d5123'), FF(0x8000), ('andr4.bin', '65f5e98b'), A5, A5] + AS + AS + [FF(0x60000)]),
 ('Android (prototype, early build)', 'androidpo', 'androidp', 'Nasco', '1987', 'FB,FC', ANDO,
  [('mitsubishi__ad1__m5l27256k.toppcb.k1', '25ab85eb'), ('mitsubishi__ad-3__m5l27256k.toppcb.g1', '6cf5f48a'), ('mitsubishi__ad2__m5l27256k.toppcb.j1', 'e41426be'),
   ('mitsubishi__ad-4__m5l27256k.toppcb.n6', '13c38fe4'), B5, B5] + BS + BS + [FF(0x60000)]),
]

def mra(title, name, parent, maker, year, default, dips, roms):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>himeshikibu</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>',
         '\t<players>2 (alternating)</players>', '\t<joystick>8-way</joystick>',
         '\t<buttons names="Button 1,Button 2,Button 3,Start 1P,Start 2P,Coin,Service,Pause" default="A,B,X,Start,R,Select,Y,L"></buttons>', '',
         f'\t<switches default="{default}" base="0">']
    for n, bits, ids, vals in dips:
        v = f' values="{vals}"' if vals else ''
        x.append(f'\t\t<dip bits="{bits}" name="{e(n)}" ids="{e(ids)}"{v}/>')
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part repeat="{r[1]}">{r[0]}</part>' if isinstance(r[1], int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in roms]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
