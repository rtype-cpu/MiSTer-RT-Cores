#!/usr/bin/env python3
# make_mra.py: writes the .mra files into ../releases
import os
S={
'quantum':('Quantum (rev 2)','',[('136016-201.2e','7e7be63a','136016-206.3e','2d8f5759'),('136016-102.2f','408d34f4','136016-107.3f','63154484'),('136016-203.2hj','bdc52fad','136016-208.3hj','dab4066b'),('136016-104.2k','bf271e5c','136016-109.3k','d2894424'),('136016-105.2l','13ec512c','136016-110.3l','acb50363')]),
'quantum1':('Quantum (rev 1)','_alternatives/_Quantum/',[('136016-101.2e','5af0bd5b','136016-106.3e','f9724666'),('136016-102.2f','408d34f4','136016-107.3f','63154484'),('136016-103.2hj','948f228b','136016-108.3hj','e4c48e4e'),('136016-104.2k','bf271e5c','136016-109.3k','d2894424'),('136016-105.2l','13ec512c','136016-110.3l','acb50363')]),
'quantump':('Quantum (prototype)','_alternatives/_Quantum/',[('quantump.2e','176d73d3','quantump.3e','12fc631f'),('quantump.2f','b64fab48','quantump.3f','a52a9433'),('quantump.2hj','5b29cba3','quantump.3hj','c64fc03a'),('quantump.2k','854f9c09','quantump.3k','1aac576c'),('quantump.2l','1285b5e7','quantump.3l','e19de844')]),
}
for s,(name,d,roms) in S.items():
    zips='quantum.zip' if s=='quantum' else s+'.zip|quantum.zip'
    parts=''
    for h,hc,l,lc in roms:
        parts+=f'''		<interleave output="16">
			<part name="{h}" crc="{hc}" map="01"/>
			<part name="{l}" crc="{lc}" map="10"/>
		</interleave>
'''
    x=f'''<misterromdescription>
	<name>{name}</name>
	<setname>{s}</setname>
{"" if s=="quantum" else "	<parent>quantum</parent>" + chr(10)}	<mameversion>0276</mameversion>
	<rbf>quantum</rbf>
	<year>1982</year>
	<manufacturer>General Computer Corporation (Atari license)</manufacturer>
	<resolution>15kHz</resolution>
	<rotation>vertical (ccw)</rotation>
	<flip>yes</flip>
	<players>2 (alternating)</players>
	<joystick>trackball</joystick>
	<special_controls>trackball</special_controls>
	<num_buttons>0</num_buttons>
	<buttons names="Start 1P,Start 2P,Left Coin,Right Coin,Aux Coin,Self Test,Pause" default="Start,R,Select,X,Y,,L"></buttons>

	<switches default="00,00" base="0">
		<dip bits="6,7" name="Coinage" ids="1C 1C,Free Play,2C 1C,1C 2C"/>
		<dip bits="4,5" name="Right Coin" ids="x1,x5,x4,x6"/>
		<dip bits="3" name="Left Coin" ids="x1,x2"/>
		<dip bits="0,2" name="Bonus Coins" ids="None,1 each 5,1 each 4,None (3),None (4),1 each 3,2 each 4,None (7)"/>
	</switches>

	<rom index="0" zip="{zips}" md5="none">
{parts}		<part name="136002-125.6h" crc="5903af03"/>
	</rom>
	<nvram index="4" size="256"/>
</misterromdescription>
'''
    p=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','releases',d); os.makedirs(p,exist_ok=True)
    open(os.path.join(p,name+'.mra'),'w').write(x)
