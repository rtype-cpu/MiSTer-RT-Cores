#!/usr/bin/env python3
"""Writes the .mra files into ../releases from games.json (names, checksums and
switches as in MAME's freekick.cpp). With a folder of ROM zips and an output
folder it writes the ROM images for the simulation instead:
    make_mra.py images <folder with zips> <output folder>"""
import json, os, sys, zipfile, zlib
from xml.sax.saxutils import escape
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', 'releases'); SIZE = 0x42600
GAMES = json.load(open(os.path.join(HERE, 'games.json')))

def images(zips, out):
    os.makedirs(out, exist_ok=True); missing = 0
    for g in GAMES:
        files = {}
        for z in (g['name'], g['parent']):
            p = os.path.join(zips, f'{z}.zip')
            if z and os.path.exists(p):
                a = zipfile.ZipFile(p)
                for i in a.infolist(): files.setdefault(i.CRC, a.read(i))
        rom = bytearray(SIZE); bad = []
        for p in g['parts']:
            d = files.get(int(p['crc'], 16))
            if d is None: bad.append(p['file']); continue
            rom[p['at']:p['at'] + p['len']] = d[p['offset']:p['offset'] + p['len']]
        if bad: print(g['name'], 'missing:', *sorted(set(bad))); missing += 1; continue
        open(os.path.join(out, g['name'] + '.rom'), 'wb').write(rom)
        # settings for the simulation: board number and switches
        open(os.path.join(out, g['name'] + '.txt'), 'w').write(f"{g['mod']:#x} " + ' '.join(f'dsw{i + 1}={v:#x}' for i, v in enumerate(defaults(g))) + '\n')
    print(len(GAMES) - missing, 'images'); return missing

def defaults(g):
    r = []
    for n in ('DSW1', 'DSW2', 'DSW3'):
        v = 0xFF if n in g['dips'] else 0
        for mask, (_, default, _) in g['dips'].get(n, {}).items(): v = v & ~int(mask) | default
        r.append(v)
    return r

def mra(g):
    e = lambda s: escape(str(s), {'"': '&quot;'}); has_stick = g['mod'] & 3 != 0; dial = g['mod'] & 3 != 1
    control = {0: 'spinner', 1: '4-way', 2: 'spinner' if g['name'].startswith('free') else '4-way, spinner'}[g['mod'] & 3]
    x = ['<misterromdescription>', f"\t<name>{e(g['title'])}</name>", f"\t<setname>{g['name']}</setname>", f"\t<parent>{g['parent'] or g['name']}</parent>",
         '\t<mameversion>0289</mameversion>', '\t<rbf>gigas</rbf>', f"\t<year>{g['year']}</year>", f"\t<manufacturer>{e(g['maker'])}</manufacturer>",
         '\t<resolution>15kHz</resolution>', f"\t<rotation>{g['rotation']}</rotation>", '\t<players>2 (alternating)</players>', f'\t<joystick>{control}</joystick>',
         '\t<num_buttons>2</num_buttons>', '\t<buttons names="Button 1,Button 2,Start 1P,Start 2P,Coin,Coin 2,Pause" default="A,B,Start,R,Select,X,L"></buttons>',
         '', '\t<switches default="%s" base="0">' % ','.join(f'{v:02X}' for v in defaults(g))]
    for i, n in enumerate(('DSW1', 'DSW2', 'DSW3')):
        for mask, (name, _, vals) in sorted(g['dips'].get(n, {}).items(), key=lambda t: int(t[0])):
            mask = int(mask); lo = (mask & -mask).bit_length() - 1; hi = mask.bit_length() - 1; order = sorted(vals, key=int)
            bits = str(i * 8 + lo) if lo == hi else f'{i * 8 + lo},{i * 8 + hi}'
            ids = ','.join(vals[v].replace(', ', ' ').replace(',', ' ') for v in order); num = [int(v) >> lo for v in order]
            x.append(f'\t\t<dip bits="{bits}" name="{e(name)}" ids="{e(ids)}"' + ('' if num == list(range(1 << (hi - lo + 1))) else f' values="{",".join(map(str, num))}"') + '/>')
    zips = '|'.join(f'{z}.zip' for z in (g['name'], g['parent']) if z)
    x += ['\t</switches>', '', f"\t<rom index=\"1\"><part>{g['mod']:02X}</part></rom>", f'\t<rom index="0" zip="{zips}" md5="none">']
    at = 0
    for p in g['parts'] + [dict(at=SIZE)]:
        assert p['at'] >= at, (g['name'], p)
        if p['at'] > at: x.append(f"\t\t<part repeat=\"0x{p['at'] - at:X}\">00</part>")
        at = p['at']
        if 'file' in p:
            cut = '' if p['len'] == p['size'] else f" offset=\"0x{p['offset']:X}\" length=\"0x{p['len']:X}\""
            x.append(f"\t\t<part name=\"{e(p['file'])}\" crc=\"{p['crc']}\"{cut}/>"); at += p['len']
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if len(sys.argv) == 4 and sys.argv[1] == 'images': sys.exit(images(sys.argv[2], sys.argv[3]) != 0)
for g in GAMES: open(os.path.join(OUT, g['title'].replace('/', '-') + '.mra'), 'w').write(mra(g))
print(len(GAMES), 'files')
