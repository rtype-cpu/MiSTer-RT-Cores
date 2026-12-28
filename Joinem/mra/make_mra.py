# writes the .mra files into this folder: make_mra.py <folder with the ROM zips>
import zipfile,sys,os
H=os.path.dirname(os.path.abspath(__file__)); Z=sys.argv[1]
JD=[("Coin A","0,1","1 Coin/1 Play,2 Coins/1 Play,1 Coin/3 Plays,4 Coins/3 Plays"),("Coin B","2,3","1 Coin/1 Play,2 Coins/1 Play,3 Coins/1 Play,4 Coins/3 Plays"),("Lives","4","3,5"),("Bonus Life","5","Every 30000,30000 Only")]
J2=[("Cabinet","8","Cocktail,Upright"),("Unknown SW2-2","9","Off,On"),("Unknown SW2-3","10","Off,On"),("Unknown SW2-4","11","Off,On"),("Unknown SW2-5","12","Off,On"),("Service Mode","13","Off,On"),("Unknown SW2-7","14","Off,On")]
U1=[("Unknown SW1-7","6","Off,On"),("Unknown SW1-8","7","Off,On")]
L=[("Coinage","0,3","1 Coin/1 Play,1 Coin/2 Plays,1 Coin/3 Plays,1 Coin/4 Plays,2 Coins/1 Play,2 Coins/2 Plays,2 Coins/3 Plays,2 Coins/4 Plays,3 Coins/1 Play,3 Coins/2 Plays,3 Coins/3 Plays,3 Coins/4 Plays,4 Coins/1 Play,4 Coins/2 Plays,4 Coins/3 Plays,4 Coins/4 Plays"),("Unknown SW1-5","4","Off,On"),("Bonus Life","5","20000,30000"),("Lives","6","3,5"),("Cabinet","7","Cocktail,Upright")]+[("Unknown SW2-%d"%(i+1),str(8+i),"Off,On") for i in range(8)]
# bit 1 is the monitor, bits 0 and 2 the number: a dip of the menu needs bits side by side
S=[("Monitor, Wrong Answers or Questions","0,2","Vertical 4 or 6,Vertical 2 or 4,Horizontal 4 or 6,Horizontal 2 or 4,Vertical 5 or 7,Vertical 3 or 5,Horizontal 5 or 7,Horizontal 3 or 5"),("Cabinet","3","Cocktail,Upright"),("Coinage","4","2 Coins/1 Play,1 Coin/1 Play"),("Game Ends After","5","Number of Questions,Number of Wrong Answers"),("Show Correct Answer","6","No,Yes"),("Service Mode","7","On,Off")]
C=[("255 Lives (Cheat)","15","Off,On")]
B2="Button 1,Button 2,-,-,Start 1P,Start 2P,Coin 1,Coin 2,Pause"; D2="A,B,Start,X,Select,R,L"
G=[
dict(f="Joinem",s="joinem",y=1983,m="Global Corporation",c="Maze",n=0,d=JD[:3]+[("Bonus Life","5","Every 20000,20000 Only")]+U1+J2+C,df="00,01",b=B2,bd=D2,nb=0,main=['join1.r0','join2.r2','join3.r4'],snd='join7.s0',g=['join4.p3','join5.p2','join6.p1'],p=['l82s129.11n','h82s129.12n']),
dict(f="Uncle Poo",s="unclepoo",y=1983,m="Diatec",c="Maze",n=1,d=JD+[("Difficulty (unknown)","6,7","0,1,2,3")]+J2+C,df="00,01",b=B2.replace("Button 1,Button 2","Shoot,Run"),bd=D2,nb=2,main=['01.f17','02.f14','03.f11','04.f09'],snd='08.c15',g=['07.h04','06.j04','05.k04'],p=['diatec_l.bin','diatec_h.bin']),
dict(f="Lover Boy",s="loverboy",y=1983,m="G.T Enterprise Inc",c="Maze",n=2,d=L,df="80,00",b="Button 1,-,-,-,Start 1P,Start 2P,Coin 1,Coin 2,Pause",bd="A,Start,X,Select,R,L",nb=1,main=['lover.r0','lover.r2','lover.r4','lover.r6'],snd='lover.s0',g=['lover.p3','lover.p2','lover.p1'],p=['color.n11','color.n12']),
dict(f="Super Triv (English Questions)",s="striv",fr=0),dict(f="Super Triv (French Questions)",s="strivf",fr=1)]
for x in G:
    st=x['s'].startswith('striv')
    if st: x.update(y=1985,m="Nova du Canada",c="Quiz",n=3,d=S,df="FD,00",b="Answer 1,Answer 2,Answer 3,Answer 4,Start 1P,Start 2P,Coin,-,Pause",bd="A,B,X,Y,Start,R,Select,L",nb=4)
    zn='striv' if st else x['s']; z=zipfile.ZipFile('%s/%s.zip'%(Z,zn)); I={i.filename:i for i in z.infolist()}; o=[]; tot=0
    def part(n,extra=''):
        global tot
        i=I[n]; o.append('\t\t<part name="%s" crc="%08x"%s/>'%(n.split('/')[-1] if '/' in n else n,i.CRC,extra)); return i.file_size
    def fill(to):
        global tot
        if to>tot: o.append('\t\t<part repeat="0x%x">00</part>'%(to-tot)); tot=to
    if st:
        q='strivf/' if x['fr'] else ''
        for n in ['s.triv_p1.2f','s.triv_p2.3f','pr3.5f','s.triv_cp4.6f']: tot+=part(n)
        fill(0x9000)
        for n in (['bc3.7e','bc2.6e','bc1.5e'] if q else ['s.triv_c3.7e','s.triv_c2.6e','s.triv_c1.5e']): tot+=part(q+n)
        tot+=part('s.triv_sound.5a'); fill(0x10000)
        for n in ['s.triv.5a','s.triv.4a','s.triv.2a','s.triv.1a']: tot+=part(n)
        fill(0x18000)
        for n in (['rom.u6','rom.u7','tbfd2.u8','tbfd3.u9','tbfl0.u10','tbfl1.u11','tbfl2.u12','tbft0.u13','tbft1.u14','tbfd1.u15'] if q else ['s.triv_ts0.u6','s.triv_ts1.u7','s.triv_ts2.u8','s.triv_ta0.u9','s.triv_ta1.u10','s.triv_ta2.u11','s.triv_te0.u12','s.triv_te1.u13','s.triv_tg0.u14','s.triv_tg1.u15']): tot+=part(q+n)
    else:
        for n in x['main']: tot+=part(n)
        fill(0xc000); tot+=part(x['snd']); fill(0xe000)
        for n in x['g']:
            k=0
            while k<0x2000: k+=part(n)
            tot+=k
        for n in x['p']: part(n,' offset="0" length="0x100"' if I[n].file_size>256 else ''); tot+=256
        if x['n']==2: o.append('\t\t<!-- start of the program: the board has an unknown protection chip that sends the processor to 019D. MAME changes the same bytes -->\n\t\t<patch offset="0x12">9D 01</patch>')
    zz='strivf.zip|striv.zip' if x['s']=='strivf' else zn+'.zip'
    d='\n'.join('\t\t<dip name="%s" bits="%s" ids="%s"/>'%q for q in x['d'])
    open('%s/%s.mra'%(H,x['f']),'w').write(f'''<misterromdescription>
	<name>{x['f']}</name>
	<setname>{x['s']}</setname>
	<rbf>joinem</rbf>
	<mameversion>0276</mameversion>
	<year>{x['y']}</year>
	<manufacturer>{x['m']}</manufacturer>
	<category>{x['c']}</category>
	<rotation>vertical ({'ccw' if st else 'cw'})</rotation>
	<flip>yes</flip>
	<!-- Clockwise monitor: Flip Screen (added) = {'On' if st else 'Off'}. Counterclockwise monitor: {'Off' if st else 'On'} -->
	<resolution>15kHz</resolution>
	<players>2 ({'simultaneous' if st else 'alternating'})</players>
	<joystick>{'none' if st else '8-way'}</joystick>
	<num_buttons>{x['nb']}</num_buttons>
	<buttons names="{x['b']}" default="{x['bd']}"/>
	<switches default="{x['df']}">
{d}
	</switches>
	<rom index="1"><part>{x['n']:02X}</part></rom>
	<rom index="0" zip="{zz}" md5="none">
'''+'\n'.join(o)+'\n\t</rom>\n</misterromdescription>\n')
