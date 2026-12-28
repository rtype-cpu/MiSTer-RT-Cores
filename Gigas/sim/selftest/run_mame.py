#!/usr/bin/env python3
"""Compares the core's picture with MAME's without any game ROMs: a small program
with random graphics takes the place of three games. Needs z80asm, mame and
sim/obj/tb. usage: run_mame.py [mame program]"""
import json, os, random, subprocess, sys, zipfile
here = os.path.dirname(os.path.abspath(__file__)); sim = os.path.join(here, '..'); obj = os.path.join(sim, 'obj', 'mame'); os.makedirs(obj + '/roms', exist_ok=True); os.makedirs(obj + '/images', exist_ok=True)
mame = sys.argv[1] if len(sys.argv) > 1 else 'mame'
games = {g['name']: g for g in json.load(open(os.path.join(sim, '..', 'mra', 'games.json')))}; names = ['gigasb', 'pbillrd', 'freekickb1']; rnd = random.Random(1)
for n in names:
    fk = n.startswith('free'); g = games[n]; b = os.path.join(obj, n)
    top = 'VRAM: equ %d\nLATCH: equ %d\nSTACK: equ %d\nCOUNT: equ %d\nSEED: equ %d\n' % ((0xE000, 0xF800, 0xE000, 0xD000, 0xD002) if fk else (0xD000, 0xE000, 0xD000, 0xC000, 0xC002))
    open(b + '.s', 'w').write(top + open(os.path.join(here, 'random.s')).read()); subprocess.run(['z80asm', '-o', b + '.bin', b + '.s'], check=True)
    rom = bytearray(rnd.randbytes(0x42600)); code = open(b + '.bin', 'rb').read(); rom[:len(code)] = code; rom[0x10000:0x20000] = rom[:0x10000]
    for i in range(0x42000, 0x42600): rom[i] &= 15
    if n == 'pbillrd':
        for a in range(0x2C000, 0x38000, 0x4000): rom[a + 0x2000:a + 0x4000] = rom[a:a + 0x2000]
    files = {}
    for p in g['parts']: files.setdefault(p['file'], bytearray(p['size']))[p['offset']:p['offset'] + p['len']] = rom[p['at']:p['at'] + p['len']]
    with zipfile.ZipFile(f'{obj}/roms/{n}.zip', 'w') as z:
        for f, d in files.items(): z.writestr(f, bytes(d))
    open(f'{obj}/images/{n}.rom', 'wb').write(rom)
env = dict(os.environ, LAST='601', RUNS='attract')
subprocess.run([os.path.join(sim, 'run_caps.sh'), obj + '/roms', obj + '/caps', mame, *names], check=True, env=env)
runs = [subprocess.Popen([os.path.join(sim, 'obj', 'tb'), 'cap', f'{obj}/images/{n}.rom', hex(games[n]['mod']), f'{obj}/caps/{n}/attract']) for n in names]
sys.exit(any([r.wait() for r in runs]))
