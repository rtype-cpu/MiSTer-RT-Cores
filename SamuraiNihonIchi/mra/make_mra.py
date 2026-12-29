#!/usr/bin/env python3
"""Writes the .mra files into ../releases. The ROM tables are in roms.py.

ROM image: 00000 main program (48 KB), 0C000 sound 1 (16 KB), 10000 sound 2 (16 KB), 14000 PROMs,
18000 sound 3 (32 KB), 20000 tiles, 30000 sprites (3 x 16 KB each), 40000 characters (3 x 8 KB)."""
import os
from xml.sax.saxutils import escape
from roms import ROMS
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COIN  = '1C/1C,1C/2C,1C/3C,1C/6C,2C/1C,2C/3C,3C/1C,6C/1C'
COIN6 = '1C/1C,2C/1C,3C/1C,4C/1C,5C/1C,1C/2C,1C/3C,2C/3C'
A = [('Coin A', '0,2', COIN), ('Coin B', '3,5', COIN), ('Freeze', '6', 'Off,On'), ('Cabinet', '7', 'Upright,Cocktail')]
def two(lives, *rest): return ('00,FC', A + [('Lives', '8,9', lives)] + list(rest))
# Bonus life and difficulty are not named in MAME. The programs compare the score with a
# table (00 30 50 70 or 00 50 70 90, in thousands) and use the other two for the enemies.
B1, B2K = ('Bonus Life', '10,11', 'None,30000,50000,70000'), ('Bonus Life', '10,11', 'None,50000,70000,90000')
U2 = ('Difficulty?', '12,13', '0,1,2,3')
DEMO, U3 = ('Demo Sounds', '14', 'Off,On'), ('Unknown 3', '15', 'Off,On')
SAMURAI = two('3,5,7,254', B1, U2, DEMO, U3)
HARDER  = two('2,3,4,254', B1, U2, DEMO, U3)
LADY    = two('3,5,7,255', B2K, U2, DEMO, U3)
NUNCHA  = two('3,5,7,255', B2K, U2, ('Unknown 3', '14', 'Off,On'), ('Unknown 4', '15', 'Off,On'))
YAMA    = two('3,5,7,254', B1, ('Language', '12', 'Japanese,English'), ('Unknown 2', '13', 'Off,On'), DEMO, U3)
GONG    = two('3,5,7,255')                                         # the program looks at no others
GONG    = ('00,00', GONG[1])
M660    = ('00,9C', [('Coin A', '0,2', COIN6), ('Coin B', '3,5', COIN6), ('Freeze', '6', 'Off,On'), ('Continues', '7', 'Off,On'),
           ('Lives', '8,9', '3,4,5,6'), ('Bonus Life', '10,11', '100K/300K/500K,200K/500K/800K,300K/700K/1.1M,500K/1M/1.5M'),
           ('Difficulty', '12,13', 'Easy,Normal,Hard,Very Hard'), ('Cabinet', '14', 'Upright,Cocktail'), ('Flip Screen', '15', 'On,Off')])
B2 = 'Button 1,Button 2'
# title, set, parent, game (1:0 board, 3:2 protection), year, maker, switches, buttons, stick
GAMES = [
 ('Samurai Nihon-Ichi (rev 1)', 'tsamurai', None, 0, 1985, 'Kaneko / Taito', SAMURAI, B2, 4),
 ('Samurai Nihon-Ichi', 'tsamuraia', 'tsamurai', 0, 1985, 'Kaneko / Taito', SAMURAI, B2, 4),
 ('Samurai Nihon-Ichi (bootleg, harder)', 'tsamuraih', 'tsamurai', 0, 1985, 'bootleg', HARDER, B2, 4),
 ('Lady Master of Kung Fu (rev 1)', 'ladymstr', None, 0, 1985, 'Kaneko / Taito', LADY, B2, 8),
 ('Lady Master of Kung Fu', 'ladymstra', 'ladymstr', 0, 1985, 'Kaneko / Taito', LADY, B2, 8),
 ('Nunchackun', 'nunchaku', 'ladymstr', 0, 1985, 'Kaneko / Taito', NUNCHA, B2, 8),
 ('Go Go Mr. Yamaguchi', 'yamagchi', None, 0, 1985, 'Kaneko / Taito', YAMA, 'Button 2,Button 1', 8),
 ('Mission 660 (US)', 'm660', None, 1, 1986, 'Wood Place (Taito America license)', M660, B2, 8),
 ('Mission 660 (Japan)', 'm660j', 'm660', 1, 1986, 'Wood Place (Taito license)', M660, B2, 8),
 ('Mission 660 (bootleg)', 'm660b', 'm660', 1, 1986, 'bootleg', M660, B2, 8),
 ('The Alphax Z (Japan)', 'alphaxz', None, 1, 1986, 'Ed Co. (Wood Place license)', M660, B2, 8),
 ('The 26th Z (Japan, location test)', 'the26thz', 'alphaxz', 5, 1986, 'Ed Co. (Taito license)', M660, B2, 8),
 ('VS Gong Fight', 'vsgongf', None, 2, 1984, 'Kaneko', GONG, B2, 8),
 ('VS Gong Fight (player colour fix)', 'vsgongf', None, 2, 1984, 'Kaneko', GONG, B2, 8),
 ('Ring Fighter (rev 1)', 'ringfgt', 'vsgongf', 6, 1984, 'Kaneko (Taito license)', GONG, B2, 8),
 ('Ring Fighter', 'ringfgta', 'vsgongf', 10, 1984, 'Kaneko (Taito license)', GONG, B2, 8),
]

def parts(name):
    """List of (name, crc) and numbers of padding bytes."""
    r, out, at = ROMS[name], [], 0
    def pad(to):
        nonlocal at
        assert to >= at, (name, hex(to), hex(at))
        if to > at: out.append(to - at)
        at = to
    def add(region, base):
        nonlocal at
        for n, off, size, crc in r[region][1]:
            pad(base + off); out.append((n, crc)); at += size
    def planes(region, base, room):
        nonlocal at
        step = r[region][0] // 3
        roms = r[region][1]
        for p in range(3):
            n, off, size, crc = roms[p]; assert off == p * step
            pad(base + p * room)
            # a chip that is smaller than its place in MAME is followed by zeros, a smaller place repeats
            for k in range(room // step): pad(base + p * room + k * step); out.append((n, crc)); at += size
    add('maincpu', 0); add('audiocpu', 0xC000)
    if 'audio2' in r: add('audio2', 0x10000)
    add('proms', 0x14000)
    if 'audio3' in r: add('audio3', 0x18000)
    if r['gfx1'][1]: planes('gfx1', 0x20000, 0x4000)
    planes('gfx3', 0x30000, 0x4000); planes('gfx2', 0x40000, 0x2000)
    pad(0x46000)
    return out

def mra(title, name, parent, game, year, maker, dips, buttons, ways):
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>samurainihonichi</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', f'\t<players>2 ({"simultaneous" if game & 3 == 2 else "alternating"})</players>', f'\t<joystick>{ways}-way</joystick>',
         f'\t<buttons names="{e(buttons)},Start 1P,Start 2P,Coin,Service,Pause,Coin 2" default="A,B,Start,R,Select,,L,"></buttons>', '', f'\t<switches default="{dips[0]}" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in dips[1]]
    zips = f'{name}.zip|{parent}.zip' if parent else f'{name}.zip'
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{game:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part repeat="0x{r:X}">00</part>' if isinstance(r, int) else f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in parts(name)]
    # One player: the program sets the colour of the challenger twice and never that of the
    # player, who stays black. C540 at 2DFB should be C500; Ring Fighter does it right.
    if 'colour fix' in title: x.append('\t\t<patch offset="0x2DFD">00</patch>')
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
