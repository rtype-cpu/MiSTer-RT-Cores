"""Writes the MRA files: make_mra.py <folder with videopin.zip and solarwar.zip> <output folder>"""
import sys, zipfile, zlib, os
sys.path.insert(0, os.path.dirname(__file__))
zips, out = sys.argv[1:]
PROMS = {
 'videopin': (['34242-01.e0','34243-01.d0','34250-01.h1','34244-01.c0','34252-01.e1','34246-01.a0','34251-01.f1','34245-01.b0'],
              ['34237-01.k0','34238-01.j0','34249-01.h1','34240-01.h0','34247-01.k1','34239-01.h0','34248-01.j1','34241-01.f0']),
 'solarwar': (['36159-01.e0','36160-01.d0','36167-01.h1','36161-01.c0','36169-01.e1','36163-02.a0','36168-01.f1','36162-02.b0'],
              ['36154-01.k0','36155-01.j0','36166-01.h1','36157-01.h0','36164-01.k1','36156-02.h0','36165-01.j1','36158-02.f0'])}
EPROMS = ['034253-01.m0','034254-01.h2','034255-01.j2','034256-01.k2']
DIPS = '''		<dip name="Coinage" bits="6,7" ids="Free Play,1 Coin/2 Credits,1 Coin/1 Credit,2 Coins/1 Credit"/>
{lang}		<dip name="Balls" bits="3" ids="5,3"/>
		<dip name="Replay" bits="2" ids="On,Off (80000 points)"/>
		<dip name="Extra Ball" bits="1" ids="On,Off (50000 points)"/>
		<dip name="Replay Level" bits="0" ids="180000 (5 balls: 300000),{hi}"/>'''
SETS = [('videopin', 'videopin', 'Video Pinball', 0, '89', 'Video Pinball'),
        ('videopina', 'videopin', 'Video Pinball (4 ROMs version)', 2, '89', 'Video Pinball'),
        ('solarwar', 'solarwar', 'Solar War', 1, '39', 'Solar War')]
for name, z, title, board, dsw, _ in SETS:
    zf = zipfile.ZipFile(f'{zips}/{z}.zip')
    crc = lambda n: '%08x' % zlib.crc32(zf.read(n))
    pair = lambda l, h: f'''		<interleave output="16">
			<part name="{l.split('/')[-1]}" crc="{crc(l)}" map="01"/>
			<part name="{h.split('/')[-1]}" crc="{crc(h)}" map="10"/>
		</interleave>'''
    pairs = [(f'videopina/{n}',) * 2 for n in EPROMS] if board == 2 else list(zip(*PROMS[z]))
    pairs.append(('34259-01.d5', '34258-01.c5'))
    lang = '' if board == 1 else '		<dip name="Language" bits="4,5" ids="English,German,French,Spanish"/>\n'
    dips = DIPS.format(lang=lang, hi='300000 (5 balls: 500000)' if board == 1 else '210000 (5 balls: 350000)')
    zipn = 'videopina.zip|videopin.zip' if board == 2 else f'{z}.zip'
    text = f'''<misterromdescription>
	<name>{title}</name>
	<setname>{name}</setname>
	<rbf>videopinball</rbf>
	<mameversion>0289</mameversion>
	<year>1979</year>
	<manufacturer>Atari</manufacturer>
	<category>Pinball</category>
	<region>World</region>
	<rotation>vertical (ccw)</rotation>
	<flip>yes</flip>
	<resolution>15kHz</resolution>
	<players>1-4 (alternating)</players>
	<num_buttons>4</num_buttons>
	<buttons names="Left Flipper,Right Flipper,Ball Shooter,Nudge,Start,Coin,Pause,Coin 2,Tilt" default="A,B,X,Y,Start,Select,L,R"/>
	<switches default="{dsw}">
{dips}
	</switches>
	<rom index="1"><part>{board:02x}</part></rom>
	<rom index="0" zip="{zipn}" md5="none">
''' + '\n'.join(pair(*p) for p in pairs) + f'''
		<part name="34257-01.m1" crc="{crc('34257-01.m1')}"/>
	</rom>
</misterromdescription>
'''
    open(f'{out}/{title}.mra', 'w').write(text)
