#!/usr/bin/env python3
"""Writes the .mra files into ../releases. All facts about the sets are in this file."""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'releases')
CH = ['dac8cff7', 'a97ab879', '79952015', 'f09da428']
def q(names, crcs): return list(zip(names, crcs.split()))
QN = ['{}_lo.u2', '{}_hi.u1', '{}_lo.u4', '{}_hi.u3', '{}_lo.u6', '{}_hi.u5', '{}_lo.u8', '{}_hi.u7']
def qn(*t): return [QN[i].format(t[i // 2]) for i in range(8)]
SETS = [
 ('trvmstr', 'Trivia Master (set 1)', 'Enerdyne Technologies Inc.', [('ic30.bin', '4ccd0537'), ('ic28.bin', '782a2b8c'), ('ic26.bin', '1362010a')], ['ic44.bin', 'ic46.bin', 'ic48.bin', 'ic50.bin'], ['ic64.bin'],
  q(qn('sport', 'etain', 'sex', 'scien'), '24f30489 d64a7480 a2af9709 82a60dea f2ecfa88 de4a6c4b 01a01ff1 0bc68078')),
 ('trvmstra', 'Trivia Master (set 2)', 'Enerdyne Technologies Inc.', [('ic30a.bin', '4c175c45'), ('ic28a.bin', '3a8ca87d'), ('ic26a.bin', '3c655400')], ['ic44.bin', 'ic46.bin', 'ic48.bin', 'ic50.bin'], ['ic64.bin'],
  q(qn('enter', 'sports', 'sex2', 'comic'), 'a65b8f83 caede447 d5317b26 9f706db2 b73f2e31 bf654110 109bd359 8e8b5f71')),
 ('trvmstrb', 'Trivia Master (set 3)', 'Enerdyne Technologies Inc.', [('ic30b.bin', 'd3eb4197'), ('ic28b.bin', '70322d65'), ('ic26b.bin', '31dfa9cf')], ['ic44.bin', 'ic46.bin', 'ic48.bin', 'ic50.bin'], ['ic64.bin'],
  q(qn('earlytv', 'sex', 'rock', 'lifesci'), 'dbfce45f c8f5a02d 27a4ff7a de84fc2f ec1df27b 8a4eccc9 b58ba9eb e03dfa12')),
 ('trvmstrc', 'Trivia Master (set 4)', 'Enerdyne Technologies Inc.', [('jaleco.30', '9a80c5a7'), ('jaleco.28', '70322d65'), ('jaleco.26', '3431a2ba')], ['jaleco.44', 'jaleco.46', 'jaleco.48', 'jaleco.50'], ['jaleco.64'],
  q(['jaleco.' + c for c in '21436587'], '1ad4c446 9c308849 38dd45cd 83b5465b 4a2263a7 bd31f382 b73f2e31 bf654110')),
 ('trvmstrd', 'Trivia Master (set 5)', 'Enerdyne Technologies Inc.', [('ic30', '9a80c5a7'), ('ic28', '70322d65'), ('ic26', '31dfa9cf')], ['ic44', 'ic46', 'ic48', 'ic50'], ['ic64'],
  q(qn('rock', 'history_geo', 'sports', 'earlytv'), 'ec1df27b 8a4eccc9 15686fb3 86bb748f d5317b26 9f706db2 dbfce45f c8f5a02d')),
 ('trvgns', 'Trivia Genius', 'bootleg', [('trvgns.30', 'a17f172c'), ('trvgns.28', '681a1bff'), ('trvgns.26', '5b4068b8')], ['trvgns.44', 'trvgns.46', 'trvgns.48', 'trvgns.50'], ['82s129.ic63.bin', '82s129.ic64.bin'],
  q(['trvgns.u' + c for c in '21436587'], '109bd359 8e8b5f71 b73f2e31 bf654110 4a2263a7 bd31f382 dbfce45f c8f5a02d')),
]
def part(n, c, extra=''): return f'\t\t<part name="{n}" crc="{c}"{extra}/>'
for s, name, maker, prog, chars, proms, quest in SETS:
    zips = 'trvmstr.zip' if s == 'trvmstr' else f'{s}.zip|trvmstr.zip'
    x = ['<misterromdescription>', f'\t<name>{name}</name>', f'\t<setname>{s}</setname>', '\t<rbf>TriviaMaster</rbf>', '\t<mameversion>0276</mameversion>', '\t<year>1985</year>',
         f'\t<manufacturer>{maker}</manufacturer>', '\t<category>Quiz</category>', '\t<rotation>vertical (cw)</rotation>', '\t<flip>yes</flip>', '\t<resolution>15kHz</resolution>', '\t<players>4 (alternating)</players>', '\t<num_buttons>4</num_buttons>',
         '\t<buttons names="@BUTTONS@" default="@KEYS@"/>', '@SWITCHES@', f'\t<rom index="0" zip="{zips}" md5="none">', '\t\t<!-- questions -->']
    x += [part(n, c) for n, c in quest] + ['\t\t<!-- program -->']
    if s == 'trvmstra': x += [part(*prog[0], ' offset="0" length="0x1000"'), part(*prog[1], ' offset="0" length="0x1000"'), part(*prog[2])]
    else: x += [part(*p) for p in prog] + ['\t\t<part repeat="0x1000">00</part>']
    x += ['\t\t<!-- characters -->'] + [part(n, c) for n, c in zip(chars, CH if s != 'trvgns' else ['cd67f2cb', 'f4021941', '6d05845e', 'ac292be8'])]
    pc = ['e9915da8'] * 2 if s != 'trvgns' else ['8ab6076a', 'c766c54a']
    x += ['\t\t<!-- colours IC63, IC64 -->' if s == 'trvgns' else '\t\t<!-- colours: IC63 was not dumped, IC64 stands in for it as in MAME -->'] + [part(n, c) for n, c in zip(proms * (2 if len(proms) == 1 else 1), pc)]
    x += ['\t</rom>', '</misterromdescription>', '']
    open(os.path.join(OUT, name + '.mra'), 'w').write('\n'.join(x).replace('@BUTTONS@', 'A / Start 1,B / Start 2,C / Start 3,D / Start 4,Coin 1,Coin 2,Service,Pause').replace('@KEYS@', 'A,B,X,Y,Select,Start,R,L')
      .replace('@SWITCHES@', '''	<switches default="44" base="0" page_id="1" page_name="Switches">
		<dip bits="0,1" name="Orientation" ids="Vertical,Horizontal,Vert 180,Horiz 180"/>
		<dip bits="2" name="Turn for Players 2 and 4" ids="Off,On"/>
		<dip bits="3" name="Show Correct Answer" ids="Yes,No"/>
		<dip bits="4,5" name="Coinage" ids="1C/1C,2C/1C,1C/2C,Free Play"/>
		<dip bits="6" name="Number of Questions" ids="5,7"/>
		<dip bits="7" name="Cabinet" ids="Upright,Cocktail"/>
	</switches>'''))
