#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COIN = ','.join(['1c/1cr'] + [f'1c/{n}cr' for n in range(2, 9)] + ['2c/1cr', '2c/3cr', '3c/1cr', '3c/2cr'])
DIPS = [('Continue at last place', '0', 'Off,On', None), ('Coinage', '1,4', COIN, None),
    ('1st Bonus', '5,7', '10K,20K,30K,40K,50K,60K,70K,None', None), ('2nd Bonus after', '8,9', '30K,40K,100K,None', None),
    ('Lives', '10,11', '1,2,3,5', None), ('Freeze', '12', 'Off,On', None), ('Demo Sounds', '13', 'On,Off', None),
    ('Cabinet', '14', 'Upright,Cocktail', None), ('Bonus every 2nd', '15', 'No,Yes', None)]
BUTTONS = ('Hand Left,Hand Right,Start 1P,Start 2P,Coin,Service,Pause', 'Y,A,Start,R,Select,,L')

SOUND = [('mu.2j', '420adbd4'), ('s1.10a', 'c0bcc301'), ('s2.10b', '96aa11ca'), ('b1.2c', '8ce3a403'), ('b2.2b', '0df28913')]
LAST = [('h', '332584de'), ('a2001.clr', '1b16b907')]
GAMES = [
    ('Joyful Road (Japan)', 'joyfulr', None, 'SNK', [('m1j.10e', '1fe86e25'), ('m2j.10d', 'b144b9a6')],
        [('f1j.1g', '93c3c17e'), ('f2j.3g', 'b3fb5bd2'), ('f3j.5g', '772a7527')]),
    ('Munch Mobile (US)', 'mnchmobl', 'joyfulr', 'SNK (Centuri license)', [('m1.10e', 'a4bebc6a'), ('m2.10d', 'f502d466')],
        [('f1.1g', 'b75411d4'), ('f2.3g', '539a43ba'), ('f3.5g', 'ec996706')])]

def mra(title, name, parent, maker, program, sprites):
    x = ['<misterromdescription>', f'\t<name>{title}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>joyfulroad</rbf>', '\t<year>1983</year>', f'\t<manufacturer>{maker}</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>8-way</joystick>', f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="00,08" base="0">']
    for n, bits, ids, vals in DIPS:
        x.append(f'\t\t<dip bits="{bits}" name="{n}" ids="{ids}"' + (f' values="{vals}"' if vals else '') + '/>')
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{name + ".zip|" if parent else ""}joyfulr.zip" md5="none">']
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in program + SOUND + sprites + LAST]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
