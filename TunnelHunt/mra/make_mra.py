"""Writes the MRA files: make_mra.py <folder with tunhunt.zip> <output folder>"""
import sys, zipfile, zlib
zips, out = sys.argv[1:]
zf = zipfile.ZipFile(f'{zips}/tunhunt.zip')
SETS = [('tunhunt', 'Tunnel Hunt', '1979', 'Atari', '136000.103', 'tunhunt.zip'),
        ('tunhuntc', 'Tunnel Hunt (Centuri)', '1981', 'Atari (Centuri license)', 'tunhuntc/003.j1', 'tunhuntc.zip|tunhunt.zip')]
for name, title, year, maker, j1, zipn in SETS:
    parts = ['001.lm1', '002.k1', j1, '004.fh1', '005.ef1', '006.d1',                 # program 5000-7FFF
             '019.c10', '016.a8', '017.b8', '013.d11', '014.c11', '015.n4', '018.h9']  # pictures and PROMs
    lines = '\n'.join(f'''		<part name="{p.split('/')[-1]}" crc="{zlib.crc32(zf.read(p)):08x}"/>''' for p in parts)
    open(f'{out}/{title}.mra', 'w', newline='\n').write(f'''<misterromdescription>
	<name>{title}</name>
	<setname>{name}</setname>
	<rbf>tunnelhunt</rbf>
	<mameversion>0289</mameversion>
	<year>{year}</year>
	<manufacturer>{maker}</manufacturer>
	<category>Shooter</category>
	<region>World</region>
	<rotation>vertical (cw)</rotation>
	<flip>yes</flip>
	<resolution>15kHz</resolution>
	<players>1</players>
	<joystick>analog</joystick>
	<num_buttons>2</num_buttons>
	<buttons names="Fire,Shield,Start,Coin,Coin 2,Pause,Tilt" default="A,B,Start,Select,-,-,-"/>
	<switches default="02,09">
		<dip name="Coinage" bits="0,1" ids="Free Play,1 Coin/2 Plays,1 Coin/1 Play,2 Coins/1 Play"/>
		<dip name="Coin 2 Value" bits="2,3" ids="1,4,5,6"/>
		<dip name="Coin 1 Value" bits="4" ids="1,2"/>
		<dip name="Bonus Coins" bits="5,6" ids="None,2 Coins give 1 extra,4 Coins give 1 extra,5 Coins give 1 extra"/>
		<dip name="Lives" bits="8,9" ids="2,3,4,5"/>
		<dip name="Bonus Life" bits="10,11" ids="None,30000 and 100000,60000 and 100000,90000 and 100000"/>
		<dip name="Language" bits="12,13" ids="English,German,French,Spanish"/>
	</switches>
	<rom index="0" zip="{zipn}" md5="none">
{lines}
	</rom>
</misterromdescription>
''')
