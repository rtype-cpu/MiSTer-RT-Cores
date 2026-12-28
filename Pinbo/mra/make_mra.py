#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
COINB = '1 Coin/1 Credit,2 Coins/1 Credit'
COINA = ('Coin 1', '1,3', '1 Coin/1 Credit,2 Coins/1 Credit,1 Coin/3 Credits,1 Coin/1 Credit,1 Coin/2 Credits,1 Coin/1 Credit,1 Coin/6 Credits,1 Coin/1 Credit')
def pinbo(lives):
    return [('Cabinet', '0', 'Cocktail,Upright'), COINA, ('Lives', '4,5', lives), ('Coin 2', '6', COINB), ('Bonus Life', '8', '500000 and 1000000,None'),
            ('Controls', '9', 'Reversed,Normal'), ('Demo Sounds', '11', 'Off,On')]
LASSO = [('Cabinet', '0', 'Cocktail,Upright'), COINA, ('Lives', '4,5', '3,4,5,3'), ('Coin 2', '6', COINB), ('Warm-Up Instructions', '7', 'No,Yes'),
         ('Warm-Up', '8', 'Yes,No'), ('Warm-Up Language', '9', 'English,German'), ('Invulnerability (Cheat)', '11', 'Off,On')]
GFX = [('rom6.a1', '74fe8e98'), ('rom8.c1', '5a800fe7')]
PROM = [('red.l10', 'e6c9ba52'), ('green.k10', '1bf2d335'), ('blue.n10', 'e41250ad')]
PINBO = 'Left Flipper / Launch,Right Flipper'     # seen in MAME's pictures: 1804 bit 5 is the left one and the launcher
GAMES = {
 'pinbo':  ('Pinbo (set 1)', 1984, 'Jaleco', 'pinbo.zip', '01,0A', pinbo('3,4,5,99 (Cheat)'), [('rom2.b7', '9a185338'), ('rom3.e7', '1cd1b3bd'), ('rom4.h7', 'ba043fa7'), ('rom5.j7', 'e71046c4'), ('rom1.s8', 'ca45a1be'), 0x6000] + GFX + [('rom7.d1', '327a3c21')] + PROM),
 'pinboa': ('Pinbo (set 2)', 1984, 'Jaleco', 'pinboa.zip|pinbo.zip', '01,0A', pinbo('1,2,3,99 (Cheat)'), [('rom2.b7', '9a185338'), ('6.bin', 'f80b204c'), ('5.bin', 'c57fe503'), ('4.bin', 'd632b598'), ('8.bin', '32d1df14'), 0x6000] + GFX + [('2.bin', '33cac92e')] + PROM),
 'pinbos': ('Pinbo (bootleg)', 1985, 'bootleg (Strike)', 'pinbos.zip|pinboa.zip|pinbo.zip', '01,0A', pinbo('1,2,3,99 (Cheat)'), [('b4.bin', 'd9452d4f'), ('b5.bin', 'f80b204c'), ('b6.bin', 'ae967d83'), ('b7.bin', '7a584b4e'), ('b8.bin', '32d1df14'), 0x6000] + GFX + [('rom7.d1', '327a3c21')] + PROM),
 'lasso':  ('Lasso', 1982, 'SNK', 'lasso.zip', '81,00', LASSO, [('wm3', 'f93addd6'), ('wm4', '77719859'), 0x4000, ('wmc', '8b4eb242'), ('wmb', '4658bcb9'), ('wma', '2e7de3e9'), 0x1000, ('wm5', '7dc3ff07'), 0x3000,
            ('wm1', '7db77256'), 0x2000, ('wm2', '9e7d0b6f'), 0x2000, 0x4000, ('82s123.69', '1eabb04d'), ('82s123.70', '09060f8c')]),
}
e = lambda s: escape(str(s), {'"': '&quot;'})
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for name, (title, year, maker, zips, default, dips, roms) in GAMES.items():
        lasso = name == 'lasso'
        x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', '\t<mameversion>0276</mameversion>', '\t<rbf>pinbo</rbf>',
             f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>', '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
             '\t<players>2 (alternating)</players>', f'\t<joystick>{4 if lasso else 8}-way</joystick>', '\t<special_controls></special_controls>', '\t<num_buttons>2</num_buttons>',
             f'\t<buttons names="{"Lasso,Shoot" if lasso else PINBO},Start 1P,Coin,Start 2P,Coin 2,Pause" default="A,B,Start,Select,R,L,X"></buttons>', '', f'\t<switches default="{default}" base="0">']
        x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in dips]
        x += ['\t</switches>', '', f'\t<rom index="1"><part>{int(lasso):02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
        x += [f'\t\t<part repeat="0x{r:X}">00</part>' if isinstance(r, int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in roms]
        x += ['\t</rom>', '</misterromdescription>', '']
        open(os.path.join(OUT, title + '.mra'), 'w').write('\n'.join(x))
