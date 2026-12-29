"""Writes the MRA files: make_mra.py <cocoloco.zip> <output folder>"""
import sys, zipfile, zlib
z = zipfile.ZipFile(sys.argv[1])
SETS = [
	('cocoloco', 'Coco Loco', 'Petaco S.A.', '', ['coco1-c.b1', 'coco1-d.b1', 'coco1-e.c1', 'coco1-f.c1', 'coco1-g.e1', 'coco1-h.e1']),
	('cocolocoa', 'Coco Loco (Recel)', 'Recel S.A.', 'cocolocoa/', ['coco1-c1.b1', 'coco1-d1.bc1', 'coco1-e1.c1', 'coco1-f1.d1', 'coco1-g1.de1', 'coco1-h1.e1']),
	('cocolocob', 'Coco Doble (Coco Loco set 3)', 'Petaco S.A.', 'cocolocob/', ['b1.bin', 'b-c1.bin', 'c1.bin', 'd1.bin', 'd-e1.bin', 'e1.bin']),
]
GAME = '''		<dip name="Player Speed" bits="0" ids="Fast,Slow"/>
		<dip name="Monster Speed" bits="1" ids="Fast,Slow"/>
		<dip name="Monsters Leave After" bits="2,3" ids="Long,Medium Long,Medium Short,Short"/>
'''
GAME2 = '''		<dip name="Extra Life" bits="10,11" ids="10000,15000,20000,30000"/>
		<dip name="Lives" bits="12" ids="2,3"/>
		<dip name="Monsters" bits="13" ids="4,5"/>
		<dip name="Blue Monster Time" bits="14,15" ids="Long,Medium Long,Medium Short,Short"/>
'''
PLAIN = '		<dip name="Coins" bits="8,9" ids="50p 2 Plays / 25p 1 Play,50p 4 / 25p 2,50p 3 / 25p 1 then 2,50p 5 / 25p 2 then 3"/>\n'
RECEL = ('		<dip name="Coin 50 Pts" bits="4,5" ids="2 Plays,3 Plays,4 Plays,5 Plays"/>\n'
         '		<dip name="Coin 50 Pts Bonus" bits="6" ids="None,1 Play per 2 Coins"/>\n'
         '		<dip name="Background Sound" bits="7" ids="Off,On"/>\n'
         '		<dip name="Coin 25 Pts" bits="8,9" ids="1 Play,2 Coins 1 Play,1 then 2 Plays,2 Coins 2 Plays"/>\n')
for name, title, maker, folder, files in SETS:
	two = name == 'cocolocob'
	parts = '\n'.join(f'\t\t<part name="{n}" crc="{zlib.crc32(z.read(folder + n)):08x}"/>' for n in files)
	zips = 'cocoloco.zip' if name == 'cocoloco' else f'{name}.zip|cocoloco.zip'
	buttons = ('names="Speed Up,Start 1P,Start 2P,Coin 50 Pts,Coin 25 Pts,Pause" default="A,Start,X,Select,R,L"' if two else
	           'names="Players / Speed Up,Start,-,Coin 50 Pts,Coin 25 Pts,Pause" default="A,Start,Select,R,L"')
	open(f'{sys.argv[2]}/{title}.mra', 'w', newline='\n').write(f'''<misterromdescription>
	<name>{title}</name>
	<setname>{name}</setname>
	<rbf>cocoloco</rbf>
	<mameversion>0276</mameversion>
	<year>1981</year>
	<manufacturer>{maker}</manufacturer>
	<category>Maze</category>
	<region>Spain</region>
	<rotation>vertical (cw)</rotation>
	<flip>yes</flip>
	<resolution>15kHz</resolution>
	<players>{"2 (simultaneous)" if two else "4 (alternating)"}</players>
	<joystick>4-way</joystick>
	<num_buttons>1</num_buttons>
	<buttons {buttons}/>
	<switches default="{"80" if name == "cocolocoa" else "00"},10">
{(GAME + (RECEL if name == "cocolocoa" else PLAIN) + GAME2).rstrip()}
	</switches>
	<rom index="0" zip="{zips}" md5="none">
{parts}
	</rom>
	<rom index="1"><part>{"01" if two else "00"}</part></rom>
</misterromdescription>
''')
