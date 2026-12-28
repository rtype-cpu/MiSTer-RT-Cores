#!/usr/bin/env python3
"""Writes the .mra file into ../releases. All game facts are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
PROG = [('479uaa01.bin', '1bc4893d', '0001'), ('479uaa02.bin', 'ae74a6d0', '0010'), ('479uaa03.bin', '5c0b176f', '0100'), ('479uaa04.bin', '01a3e4cb', '1000')]
REST = [('479_a06.bin', '8d6ac8a2'), ('479_a07.bin', '75835df8'), ('479_a05.bin', '251ae299'), ('fiveside.nv', 'aad11072')]
BUTTONS = ('Kick,Fast Roll (added),Start 1P,Start VS,Coin,Service,Test,Pause', 'A,B,Start,R,Select,,,L')
x = ['<misterromdescription>', '\t<name>Five a Side Soccer (ver UAA)</name>', '\t<setname>fiveside</setname>',
     '\t<mameversion>0276</mameversion>', '\t<rbf>fiveaside</rbf>', '\t<year>1995</year>', '\t<manufacturer>Konami</manufacturer>',
     '\t<resolution>15kHz</resolution>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>',
     '\t<players>2 (simultaneous)</players>', '\t<joystick>Trackball</joystick>', '\t<special_controls>trackball</special_controls>', '\t<num_buttons>1</num_buttons>',
     f'\t<buttons names="{BUTTONS[0]}" default="{BUTTONS[1]}"></buttons>', '',
     '\t<rom index="0" zip="fiveside.zip" md5="none">', '\t\t<interleave output="32">']
x += [f'\t\t\t<part name="{a}" crc="{b}" map="{m}"/>' for a, b, m in PROG] + ['\t\t</interleave>']
x += [f'\t\t<part name="{a}" crc="{b}"/>' for a, b in REST]
x += ['\t</rom>', '\t<nvram index="4" size="128"/>', '</misterromdescription>', '']
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'Five a Side Soccer (ver UAA).mra'), 'w').write('\n'.join(x))
