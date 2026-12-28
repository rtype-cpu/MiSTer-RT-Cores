#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
# name, bits, values from 0 up
DIPS = [
 ('Coin 1', '0,2', '5 Coins 1 Credit,1 Coin 5 Credits,3 Coins 1 Credit,1 Coin 2 Credits,4 Coins 1 Credit,1 Coin 3 Credits,2 Coins 1 Credit,1 Coin 1 Credit'),
 ('Coin 2', '3,4', '2 Coins 3 Credits,1 Coin 2 Credits,2 Coins 1 Credit,1 Coin 1 Credit'),
 ('Service Mode', '5', 'On,Off'),
 ('Continue', '6', 'Yes,No'),
 ('Unknown (1-8)', '7', 'On,Off'),
 ('Demo Sounds', '8', 'On,Off'),
 ('Difficulty', '9,10', 'Hardest,Hard,Medium,Easy'),
 ('Extra Ball', '11,12', '500k then each 1000k,200k then each 400k,100k then each 200k,50k then each 100k'),
 ('Balls', '13,14', '4,3,2,1'),
 ('Cabinet', '15', 'Cocktail,Upright'),
]
BUTTONS = ('Left Flipper,Right Flipper,Left Shake,Right Shake,Start 1P,Start 2P,Coin 1,Coin 2,Pause', 'A,B,X,Y,Start,R,Select,L')
def mix(*p):
    n = len(p); r = [f'\t\t<interleave output="{8 * n}">']
    for i, (name, crc) in enumerate(p):
        r.append(f'\t\t\t<part name="{name}" crc="{crc}" map="{"0" * (n - 1 - i)}1{"0" * i}"/>')
    return r + ['\t\t</interleave>']
one = lambda name, crc: [f'\t\t<part name="{name}" crc="{crc}"/>']
def game(file, name, setname, zips, program):
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{setname}</setname>', '\t<rbf>panicroad</rbf>',
     '\t<mameversion>0276</mameversion>', '\t<year>1986</year>', '\t<manufacturer>Seibu Kaihatsu (Taito license)</manufacturer>', '\t<category>Pinball</category>',
     '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>', '\t<resolution>15kHz</resolution>',
     '\t<players>2 (alternating)</players>', '\t<num_buttons>4</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"/>', '\t<switches default="BF,BE">']
    x += [f'\t\t<dip name="{n}" bits="{b}" ids="{i}"/>' for n, b, i in DIPS]
    x += ['\t</switches>', f'\t<rom index="0" zip="{zips}" md5="none">']
    x += mix(('2a.bin', '3ac0e5b4'), ('2b.bin', '567d327b'), ('2c.bin', 'cd77ec79'), ('2d.bin', '218d2c3e'))
    x += mix(('2j.bin', '80f05923'), ('2k.bin', '35f07bca'))
    x += mix(*program)
    x += one('22d.bin', 'eb1a46e1') + one('5d.bin', 'f3466906') + one('7d.bin', '8032c1e9')
    x += mix(('13f.bin', '4e6b3c04'), ('15f.bin', 'd735b572'))
    x += one('t5182.rom', 'd354c8fc')
    for p in ('b.14c 145d1e0d', 'a.15c c75772bc', 'c.13c 11c11bbd', '12d.bpr 0df8aa3c', '8a.bpr 908684a6', '10j.bpr 1dd80ee1', 'd.9b f99cac4b', '10l.bpr f3f29695'): x += one(*p.split())
    open(os.path.join(OUT, file), 'w', newline='\n').write('\n'.join(x + ['\t</rom>', '</misterromdescription>', '']))
os.makedirs(OUT, exist_ok=True)
game('Panic Road (Japan).mra', 'Panic Road (Japan)', 'panicr', 'panicr.zip|t5182.zip', (('2.19m', '3d48b0b5'), ('1.19n', '674131b9')))
game('Panic Road (Germany).mra', 'Panic Road (Germany)', 'panicrg', 'panicrg.zip|panicr.zip|t5182.zip', (('2g.19m', 'cf759403'), ('1g.19n', '06877f9b')))
