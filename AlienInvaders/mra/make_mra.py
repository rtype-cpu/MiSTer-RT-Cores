"""Writes the MRA file: make_mra.py <alinvade.zip> <output folder>"""
import sys, zipfile, zlib
z = zipfile.ZipFile(sys.argv[1])
parts = '\n'.join(f'\t\t<part name="{n}" crc="{zlib.crc32(z.read(n)):08x}"/>' for n in [f'alien{i}.708' for i in range(28, 34)])
open(f'{sys.argv[2]}/Alien Invaders.mra', 'w', newline='\n').write(f'''<misterromdescription>
	<name>Alien Invaders</name>
	<setname>alinvade</setname>
	<rbf>alieninvaders</rbf>
	<mameversion>0276</mameversion>
	<year>1980</year>
	<manufacturer>Forbes?</manufacturer>
	<category>Shooter</category>
	<rotation>vertical (cw)</rotation>
	<flip>yes</flip>
	<resolution>15kHz</resolution>
	<players>2 (alternating)</players>
	<joystick>2-way horizontal</joystick>
	<num_buttons>1</num_buttons>
	<buttons names="Fire,Start 1P,Start 2P,Coin,Pause" default="A,Start,X,Select,L"/>
	<switches default="05">
		<dip name="Lives" bits="0,1" ids="3,4,5,6"/>
		<dip name="Bonus Life" bits="2" ids="13200,10000"/>
	</switches>
	<rom index="0" zip="alinvade.zip" md5="none">
{parts}
	</rom>
</misterromdescription>
''')
