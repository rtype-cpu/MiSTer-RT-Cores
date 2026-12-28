#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All facts about the sets are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
Q = {
 1: ('promutrv', [('movie-tv.lo0', 'dbf03e62'), ('movie-tv.hi0', '77f09aab'), ('scifi.lo1', 'b5595f81'), ('enter3.hi1', 'a8cf603b'), ('sports3.lo2', 'bb28fa92'), ('life-sci.hi2', '975d48f4'), ('wars.lo3', 'c437f9a8'), ('soaps.hi3', '9e20614d')]),
 2: ('promutrva', [('movie-tv.lo0', 'dbf03e62'), ('movie-tv.hi0', '77f09aab'), ('rock-pop.lo1', '4252bc23'), ('rock-pop.hi1', '272aba66'), ('country.lo2', '44673138'), ('country.hi2', '3d35a612'), ('sex.lo3', '397b9c47'), ('enter3.hi3', 'a8cf603b')]),
 3: ('promutrvb', [('movie-tv.lo0.u8', 'dbf03e62'), ('movie-tv.hi0.u7', '77f09aab'), ('rock-pop.lo1.u6', '4252bc23'), ('rock-pop.hi1.u5', '272aba66'), ('country.lo2.u4', '44673138'), ('country.hi2.u3', '3d35a612'), ('enter3.lo3.u2', 'a8cf603b'), ('geninfo.hi3.u1', '2747fd74')]),
 4: ('promutrvc', [('sports.lo0.u8', 'bb28fa92'), ('sports2.hi0.u7', '4d0107d7'), ('expert.lo1.u6', '19153d1a'), ('potpouri.hi1.u5', 'cbfa6491'), ('country.lo2.u4', '44673138'), ('country.hi2.u3', '3d35a612'), ('sex3.lo3.u2', '1a2322be'), ('geninfo.hi3.u1', '2747fd74')]),
}
PROG = [('u16.u16', 'e37d48be'), ('mt44ic.44', '8d543ea4'), ('mt46ic.46', '6d6e1f68'), ('mt48ic.48', 'f2efe300'), ('mt50ic.50', 'ee89d24e'), ('ic64.prm', '1cf9c914'), ('ic63.prm', '749da5a8')]
# The dump of stm63.prm (305271cf) is bad: 8 equal values in a row, exactly ic63.prm of Progressive Music Trivia read with A0-A2 stuck at 0. So ic63.prm is used.
Q['strvmstr'] = ('strvmstr', [('sex2.lo0', '9c68b277'), ('sports.hi0', '3678fb79'), ('movies.lo1', '16cba1b7'), ('rock-pop.hi1', 'e2954db6'), ('sci-fi.lo2', 'b5595f81'), ('cars.hi2', '50310557'), ('potprri.lo3', '427eada9'), ('entrtn.hi3', 'a8cf603b')])
STM = [('stm16.u16', 'ae734db9'), ('stm44.rom', 'e69da710'), ('stm46.rom', 'd927a1f1'), ('stm48.rom', '51719714'), ('stm50.rom', 'cfc1a1d1'), ('stm64.prm', '69ebc0b8'), ('ic63.prm', '749da5a8')]
for n, (s, q) in Q.items():
    stm = s == 'strvmstr'; prog = STM if stm else PROG
    name = 'Super Trivia Master' if stm else f'Progressive Music Trivia (Question set {n})'
    zips = s + '.zip' + ('' if s == 'promutrv' else '|promutrv.zip')
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{s}</setname>', '\t<rbf>promutrv</rbf>', '\t<mameversion>0276</mameversion>', f'\t<year>{1986 if stm else 1985}</year>',
         '\t<manufacturer>Enerdyne Technologies Inc.</manufacturer>', '\t<category>Quiz</category>', '\t<rotation>vertical (ccw)</rotation>', '\t<flip>yes</flip>', '\t<resolution>15kHz</resolution>', '\t<players>4 (alternating)</players>', '\t<num_buttons>4</num_buttons>',
         '\t<buttons names="@NAMES@,Coin 1,Coin 2,Service,Pause" default="A,B,X,Y,Select,Start,R,L"/>',
         f'\t<rom index="0" zip="{zips}" md5="none">']
    x += [f'\t\t<part name="{a}" crc="{c}"/>' for a, c in q + prog]
    x += ['\t</rom>', '\t<nvram index="4" size="2048"/>', '</misterromdescription>', '']
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x).replace('@NAMES@', 'Start 1 / A,Start 2 / B,Start 3 / C,Start 4 / Select'))
