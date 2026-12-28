"""Writes the MRA files: make_mra.py <galaxygn.zip> <output folder>"""
import sys, zipfile, zlib
z = zipfile.ZipFile(sys.argv[1])
crc = {n: f'{i.CRC:08x}' for i in z.infolist() for n in [i.filename]}
main = ['gg03.bin', 'gg02.bin', 'gg01.bin', 'gg20.bin']
gfx = [f'gg{b + k}.bin' for k in range(9) for b in (54, 38, 22)]
def part(names, sub):
	r = []
	for n in names:
		m = sub.get(n, n)
		r.append(f'\t\t<part name="{m.split("/")[-1]}" crc="{crc[m]}"/>')
	return '\n'.join(r)
def write(title, setname, zips, year, maker, sub):
	open(f'{sys.argv[2]}/{title}.mra', 'w', newline='\n').write(f'''<misterromdescription>
	<name>{title}</name>
	<setname>{setname}</setname>
	<rbf>galaxygunners</rbf>
	<mameversion>0276</mameversion>
	<year>{year}</year>
	<manufacturer>{maker}</manufacturer>
	<category>Shooter</category>
	<region>Italy</region>
	<rotation>vertical (cw)</rotation>
	<flip>yes</flip>
	<resolution>15kHz</resolution>
	<players>2 (simultaneous)</players>
	<joystick>8-way</joystick>
	<num_buttons>2</num_buttons>
	<buttons names="Shot,Bomb,Start 1P,Start 2P,Coin 1,Coin 2,Pause" default="A,B,Start,X,Select,R,L"/>
	<switches default="FF,F9">
		<dip name="Coinage" bits="0,2" ids="Free Play,4 Coins 1 Credit,3 Coins 1 Credit,2 Coins 1 Credit,1 Coin 4 Credits,1 Coin 3 Credits,1 Coin 2 Credits,1 Coin 1 Credit"/>
		<dip name="Demo Sounds (no effect)" bits="3" ids="Off,On"/>
		<dip name="Allow Continue (no effect)" bits="4" ids="No,Yes"/>
		<dip name="Difficulty" bits="5,6" ids="Hardest,Harder,Hard,Normal"/>
		<dip name="Service Mode" bits="7" ids="On,Off"/>
		<dip name="Test Sound" bits="8" ids="On,Off"/>
		<dip name="Lives" bits="9,11" ids="8,7,6,5,4,3,2,1"/>
		<dip name="Bonus Life" bits="12,13" ids="40000,30000,20000,10000"/>
		<dip name="Unknown 7" bits="14" ids="On,Off"/>
		<dip name="Unknown 8" bits="15" ids="On,Off"/>
	</switches>
	<rom index="0" zip="{zips}" md5="none">
{part(main + gfx, sub)}
	</rom>
</misterromdescription>
''')
write('Galaxy Gunners', 'galaxygn', 'galaxygn.zip', 1989, 'Electronic Devices Italy', {})
write('Galaxy Gunners (1990 year hack)', 'galaxygnh', 'galaxygnh.zip|galaxygn.zip', 1990, 'Electronic Devices Italy',
      {'gg02.bin': 'galaxygnh/2_eo_a.bin', 'gg41.bin': 'galaxygnh/16_cj3_b.bin'})
