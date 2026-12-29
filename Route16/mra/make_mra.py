#!/usr/bin/env python3
"""Writes the .mra files into ../releases. Names and CRCs of the ROMs are in roms.json, the rest is here."""
import json, os
from xml.sax.saxutils import escape
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'releases')
ROMS = json.load(open(os.path.join(HERE, 'roms.json')))

CAB = [('Cabinet', '5', 'Cocktail,Upright'), ('Flip Screen', '6', 'Off,On')]
R16 = [('Lives', '0', '3,5'), ('Unused 2', '1', 'Off,On'), ('Unused 3', '2', 'Off,On'),
       ('Coinage', '3,4', '1 Coin/1 Credit,2 Coins/1 Credit,1 Coin/2 Credits,2 Coins/1 Credit (same)')] + CAB + [('Demo Sounds', '7', 'Off,On')]
R16A = [d if d[0] != 'Coinage' else ('Coinage', '3,4', '1 Coin/1 Credit,1 Coin/1 Credit (same),1 Coin/2 Credits,1 Coin/2 Credits (same)') for d in R16]
def talk(first, fifth): return first + [('2 Attackers At Wave', '2,3', '2,3,4,5'), fifth] + CAB + [('Demo Voices', '7', 'Off,On')]
KIDNAP = ('Astronauts Kidnapped', '4', 'Less Often,More Often')
STRAT = talk([('Lives', '0', '3,5'), ('Replenish Astronauts', '1', 'No,Yes')], KIDNAP)
ECHO = talk([('Lives', '0', '3,5'), ('Replenish Astronauts', '1', 'Yes,No')], KIDNAP)
SPEAK = talk([('Lives', '0,1', '3,4,5,6')], ('Bonus Life', '4', '5000,8000'))
# type of game for the core (ROM index 1): 0 Route 16, 1 Route X, 2 Stratovox, 3 Speak & Rescue, 4 Space Echo
R, S = '_alternatives/_Route 16/', '_alternatives/_Speak & Rescue/'
SUN, TEH, TAI, GAY = 'Sun Electronics', 'Sun Electronics / Tehkan (Centuri license)', 'Sun Electronics (Taito license)', 'bootleg (Gayton Games)'
GAMES = [
 ('route16', '', 'Route 16', 1981, SUN, R16, 'A0', 0), ('route16d', R, 'Route 16 (Sun Electronics, Set 2)', 1981, SUN, R16A, 'A0', 0),
 ('route16a', R, 'Route 16 (Centuri, Set 1)', 1981, TEH, R16A, 'A0', 0), ('route16b', R, 'Route 16 (Centuri, Set 2)', 1981, TEH, R16, 'A0', 0),
 ('route16c', R, 'Route 16 (Centuri, Set 3)', 1981, TEH, R16, 'A0', 0), ('route16bl', R, 'Route 16 (bootleg)', 1981, 'bootleg (Leisure and Allied)', R16, 'A0', 0),
 ('routex', R, 'Route X (bootleg, Set 1)', 1981, 'bootleg', R16, 'A0', 1), ('routexa', R, 'Route X (bootleg, Set 2)', 1981, 'bootleg', R16, 'A0', 1),
 ('speakres', '', 'Speak & Rescue', 1980, SUN, SPEAK, '20', 3), ('speakresb', S, 'Speak & Rescue (bootleg)', 1980, 'bootleg', SPEAK, '20', 3),
 ('stratvox', S, 'Stratovox (Set 1)', 1980, TAI, STRAT, '20', 2), ('stratvoxa', S, 'Stratovox (Set 2)', 1980, TAI, STRAT, '20', 2),
 ('stratvoxb', S, 'Stratovox (bootleg)', 1980, 'bootleg', STRAT, '20', 2), ('spacecho', S, 'Space Echo (Set 1)', 1980, GAY, ECHO, '20', 4),
 ('spacecho2', S, 'Space Echo (Set 2)', 1980, GAY, ECHO, '20', 4), ('speakhlp', S, 'Speak & Help', 1980, 'bootleg', ECHO, '20', 4)]

e = lambda s: escape(str(s), {'"': '&quot;'})
for name, folder, title, year, maker, dips, default, kind in GAMES:
    r = ROMS[name]; drive = r['zip'] == 'route16'
    zips = '|'.join(dict.fromkeys((name + '.zip', r['zip'] + '.zip')))
    x = ['<misterromdescription>', f'\t<name>{e(title)}</name>', f'\t<setname>{name}</setname>'] + ([f'\t<parent>{r["zip"]}</parent>'] if name != r['zip'] else [])
    x += ['\t<mameversion>0276</mameversion>', '\t<rbf>route16</rbf>', f'\t<year>{year}</year>', f'\t<manufacturer>{e(maker)}</manufacturer>',
          '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>', '\t<players>2 (alternating)</players>',
          f'\t<joystick>{"4-way" if drive else "2-way horizontal"}</joystick>', '\t<num_buttons>1</num_buttons>',
          f'\t<buttons names="{"Speed" if drive else "Fire"},Start 1P,Start 2P,Coin,Service,Pause" default="A,Start,R,Select,X,L"></buttons>',
          '', f'\t<switches default="{default}" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for n, b, i in dips]
    x += ['\t</switches>', '', f'\t<rom index="1"><part>{kind:02X}</part></rom>', f'\t<rom index="0" zip="{zips}" md5="none">']
    pos = 0
    for base, k in ((0, 'cpu1'), (0x4000, 'cpu2'), (0x6000, 'prom')):
        for off, crc in r[k]:
            if base + off > pos: x.append(f'\t\t<part repeat="0x{base + off - pos:X}">FF</part>')
            x.append(f'\t\t<part name="{e(r["names"][crc])}" crc="{crc}"/>'); pos = base + off + (0x100 if k == 'prom' else 0x800)
    os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    open(os.path.join(OUT, folder, title + '.mra'), 'w').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
