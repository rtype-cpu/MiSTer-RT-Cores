"""Writes the MRA file: make_mra.py <attckufo.zip> <output folder>"""
import sys, zipfile, zlib
z = zipfile.ZipFile(sys.argv[1])
parts = '\n'.join(f'\t\t<part name="{n}" crc="{zlib.crc32(z.read(n)):08x}"/>' for n in '12345678')
open(sys.argv[2] + '/Attack UFO.mra', 'w', newline='\n').write(f'''<misterromdescription>
	<name>Attack UFO</name>
	<setname>attckufo</setname>
	<rbf>attackufo</rbf>
	<mameversion>0276</mameversion>
	<year>1980</year>
	<manufacturer>Ryoto Electric Co.</manufacturer>
	<category>Shooter</category>
	<region>Japan</region>
	<rotation>vertical (ccw)</rotation>
	<flip>yes</flip>
	<resolution>15kHz</resolution>
	<players>2 (alternating)</players>
	<joystick>2-way horizontal</joystick>
	<num_buttons>1</num_buttons>
	<buttons names="Fire,Start 1P,Start 2P,Coin,Pause" default="A,Start,X,Select,L"/>
	<switches default="0C">
		<dip name="Ships" bits="0,1" ids="3,4,5,6"/>
		<dip name="Bonus Ship" bits="2" ids="1500,1000"/>
		<dip name="Unused" bits="3" ids="On,Off"/>
	</switches>
	<rom index="0" zip="attckufo.zip" md5="none">
{parts}
	</rom>
</misterromdescription>
''')
