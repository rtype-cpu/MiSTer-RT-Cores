import zipfile,sys,os
# Usage: make_rom.py <zip folder> <image folder>
R=sys.argv[1]+'/'
S={
'looping':('looping.zip',['loop551.bin','loop552.bin','loop553.bin','loop554b.bin','loop555.bin','loop556.bin','loop557.bin'],'loopc13.bin'),
'loopingu':('looping.zip',['vli3.5a','vli1.2a','l056-6.9a','vli9-5.8a'],'i-o.13c'),
'loopingua':('looping.zip',['vli3.5a','vli-4-3','vli-8-4','l056-6.9a','vli9-5.8a'],'i-o-v2.13c'),
'loopingub':('looping.zip',['lo12-1.2a','lo12-2.4a','vli-4-3','vli-2-4.7a','lo56-5.8a','lo56-6.9a','vli-3-7.10a'],'loopc13.bin'),
'loopinguc':('looping.zip',['lo401.a2','lo402.a4','lo403.a5','lo404.a7','lo405.a8','lo406.a9','lo407.a10'],'loopc13.bin'),
'skybump':('skybump.zip',['cpu.5a','cpu.2a','cpu.9a','cpu.8a'],'snd.13c')}
for s,(z,m,c) in S.items():
    zf=zipfile.ZipFile(R+z);n={os.path.basename(i):i for i in zf.namelist()}
    g=lambda x:zf.read(n[x])
    sk=s=='skybump'
    a=b''.join(map(g,m)).ljust(0x8000,b'\0')
    a+=g(c)[:0x800]+g('snd.13a' if sk else 'loopa13.bin')+bytes(0x1000)+g('snd.11a' if sk else 'loopa11.bin')
    a+=g([k for k in n if k.startswith('cop420')][0]).ljust(0x800,b'\0')
    a+=g('vid.8a' if sk else 'loopaa8.bin')+g('vid.6a' if sk else 'loopaa6.bin')+g('vid.clr' if sk else 'loopvp1.bin')
    assert len(a)==0xd020,hex(len(a)); open(os.path.join(sys.argv[2],s+'.img'),'wb').write(a)
