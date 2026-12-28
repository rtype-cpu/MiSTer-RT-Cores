#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
from xml.sax.saxutils import escape
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')

COIN = '1C 1C,1C 2C,1C 3C,1C 4C,1C 5C,1C 6C,1C 7C,2C 1C,2C 3C,2C 5C,3C 1C,3C 2C,3C 4C,4C 1C,4C 2C,Free Play'
EIGHT = '1,2,3,4,5,6,7,8'
# bits of the three switch blocks one after the other
DIPS = [
 ('0,3', 'Coin A', COIN), ('4,7', 'Coin B', COIN),
 ('8,9', 'Lives', '3,4,5,255 (cheat)'), ('10', 'Cabinet', 'Table,Upright'),
 ('11,13', 'Unknown 1', EIGHT), ('14', 'Unknown 2', '0,1'), ('15', 'Unused', 'Off,On'),
 ('16,18', 'Fuel Consumption', '1 (slowest),2,3,4,5,6,7,8 (fastest)'),
 ('19,21', 'Unknown 3', EIGHT), ('22,23', 'Unknown 4', '40/30,30/20,20/15,10/10'),
]
ROMS = [
 ('1.ic87', '6b2424e9'), ('2.ic86', '15111229'), ('3.ic85', 'a7782eee'), ('4.ic84', '8eb0b16b'),
 ('8.ic4', '9f9a3865'), ('9.ic5', 'b28b766c'), ('7.ic14', '2b4cbfe6'),
 ('5.m.ic68', 'a3aa5f2f'), ('6.1.ic35', 'bfddd550'),
 ('11.30.ic87', '7485eaea'), ('14.31.ic110', '0d99a33e'), ('15.32.ic111', '410fdf7c'),
 ('10.40.ic99', 'c370b177'), ('12.21.ic88', '684b7bb0'), ('13.20.ic89', 'd1ef110e'),
 ('tbp18s030.ic2', 'c366a9c5'),
]

def mra():
    e = lambda s: escape(str(s), {'"': '&quot;'})
    x = ['<misterromdescription>', '\t<name>Taxi Driver</name>', '\t<setname>taxidriv</setname>', '\t<parent>taxidriv</parent>',
         '\t<mameversion>0276</mameversion>', '\t<rbf>taxidriver</rbf>', '\t<year>1984</year>', '\t<manufacturer>Graphic Techno</manufacturer>',
         '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>',
         '\t<players>2 (alternating)</players>', '\t<joystick>4-way</joystick>',
         '\t<buttons names="Button 1,Button 2,Start 1P,Start 2P,Coin,Service,Pause" default="A,B,Start,R,Select,,L"></buttons>', '',
         '\t<switches default="00,04,00" base="0">']
    x += [f'\t\t<dip bits="{b}" name="{e(n)}" ids="{e(i)}"/>' for b, n, i in DIPS]
    x += ['\t</switches>', '', '\t<rom index="0" zip="taxidriv.zip" md5="none">']
    x += [f'\t\t<part name="{n}" crc="{c}"/>' for n, c in ROMS]
    return '\n'.join(x + ['\t</rom>', '</misterromdescription>', ''])

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, 'Taxi Driver.mra'), 'w', newline='\n').write(mra())
