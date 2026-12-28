#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COIN = '4c/1cr,3c/1cr,2c/1cr,1c/1cr,2c/3cr,1c/2cr,1c/3cr,Free Play'
DIPS = [('Lives', '0,1', '3,4,5,6', None), ('Coin A', '2,4', COIN, '3,2,1,0,6,4,5,7'), ('Extend', '5', '30K,50K', None),
    ('Difficulty', '6', 'Easy,Hard', None), ('Cabinet', '7', 'Cocktail,Upright', None),
    ('Coin B', '8,10', COIN, '3,2,1,0,6,4,5,7')]
BUTTONS = ('Button 1,Button 2,Start 1P,Start 2P,Coin,Coin 2,Service,Pause', 'A,B,Start,R,Select,,,L')

ROMS = [('2', 'f40ea53e'), ('3', '0780ef60'), ('4', '75991a24'),
    ('5', '299b05f2'), ('6', '38ae2616'), ('7', '4210f6ef'), ('8', '91a32130'), ('9', 'ccb82f09'), ('10', '5452aba1'),
    ('11', 'fe4de019'), ('16', 'a167fe9a'), ('17', '13ffe662'), ('18', 'debe6531'), ('19', '5816f947'),
    ('14', '2c0e9bbe'), ('15', 'a6eeaa50'), ('12', '7f7afe80'), ('13', 'f169b93f'),
    ('4l.bin', '2c3fa534'), ('5p.bin', '4fd96b26'), ('4m.bin', 'e0ab9a8f'), ('5n.bin', '61d85970'), ('3l.bin', 'da6fe846')]
GAMES = [('D-Day (Jaleco, set 1)', 'ddayjlc', None, ('1', 'dbfb8772')), ('D-Day (Jaleco, set 2)', 'ddayjlca', 'ddayjlc', ('1a', 'd8e4f3d4'))]

def mra(title, name, parent, first):
    x = ['<misterromdescription>', f'\t<name>{title}</name>', f'\t<setname>{name}</setname>', f'\t<parent>{parent or name}</parent>',
         '\t<mameversion>0289</mameversion>', '\t<rbf>ddayjaleco</rbf>', '\t<year>1984</year>', '\t<manufacturer>Jaleco</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<players>2 (alternating)</players>',
         '\t<joystick>4-way</joystick>', f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '', '\t<switches default="80,00" base="0">']
    for n, bits, ids, vals in DIPS:
        x.append(f'\t\t<dip bits="{bits}" name="{n}" ids="{ids}"' + (f' values="{vals}"' if vals else '') + '/>')
    x += ['\t</switches>', '', f'\t<rom index="0" zip="{name + ".zip|" if parent else ""}ddayjlc.zip" md5="none">']
    x += [f'\t\t<part name="{r[0]}" crc="{r[1]}"/>' for r in [first] + ROMS]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for g in GAMES: open(os.path.join(OUT, g[0] + '.mra'), 'w').write(mra(*g))
    print(len(GAMES), 'files')
