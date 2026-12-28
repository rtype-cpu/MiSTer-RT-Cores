"""Writes the MRA files: make_mra.py <output folder>"""
import sys
def write(title, setname, zips, disk, crc, year, players, mod, names, keys):
	open(f'{sys.argv[1]}/{title}.mra', 'w', newline='\n').write(f'''<misterromdescription>
	<name>{title.split("/")[-1]}</name>
	<setname>{setname}</setname>
	<rbf>cedarmagnet</rbf>
	<mameversion>0276</mameversion>
	<year>{year}</year>
	<manufacturer>EFO SA / Cedar</manufacturer>
	<category>Shooter</category>
	<rotation>vertical (cw)</rotation>
	<flip>yes</flip>
	<resolution>15kHz</resolution>
	<players>{players}</players>
	<joystick>8-way</joystick>
	<num_buttons>{3 - names.count('-')}</num_buttons>
	<buttons names="{names},Start 1P,Start 2P,Coin 1,Coin 2,Pause,Test" default="{keys},Start,Y,Select,R,L"/>
	<rom index="1"><part>{mod:02X}</part></rom>
	<rom index="0" zip="{zips}" md5="none">
		<part name="{disk}" crc="{crc}"/>
		<part name="magnet-master-vid-e03.bin" crc="86c4a4f0"/>
	</rom>
	<nvram index="4" size="5120"/>
</misterromdescription>
''')
write('A Day In Space', 'mag_day', 'mag_day.zip|cedmag.zip', 'adayinspace 31_3_87.img', 'bc65302d', 1987, '2 (alternating)', 1, 'Fire,Fire 2,Fire 3', 'A,B,X')
write('War Mission', 'mag_war', 'mag_war.zip|cedmag.zip', 'war mission wm 4_6_87.img', '7c813520', 1987, '2 (simultaneous)', 0, 'Guns,Bombs,-', 'A,B')
write('_alternatives/_War Mission/War Mission (WM 09-04-87)', 'mag_wara', 'mag_wara.zip|mag_war.zip|cedmag.zip', 'war mission wm 9_4_87.img', '6296ea6f', 1987, '2 (simultaneous)', 0, 'Guns,Bombs,-', 'A,B')
