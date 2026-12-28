"""mra_check.py : puts the ROM together as the .mra says (map: rightmost digit = first byte) and compares with make_rom.py's image"""
import glob, zipfile, subprocess, os, hashlib, xml.etree.ElementTree as E
R=os.path.expanduser('~/roms/'); S=os.path.dirname(os.path.abspath(__file__))+'/../'
for f in sorted(glob.glob(S+'core/releases/*.mra')):
    x=E.parse(f).getroot(); n=x.find('setname').text; r=[q for q in x.findall('rom') if q.get('index')=='0'][0]
    by={}
    for z in r.get('zip').split('|'):
        if os.path.exists(R+z):
            for i in zipfile.ZipFile(R+z).infolist(): by[i.CRC]=zipfile.ZipFile(R+z).read(i)
    g=lambda p: by[int(p.get('crc'),16)]; d=b''
    for p in r:
        if p.tag=='part': d+=g(p)
        else:
            w=int(p.get('output'))//8; b=bytearray(w*len(g(p[0])))
            for q in p:
                m=q.get('map')[::-1]
                for k,c in enumerate(m):
                    if c!='0': b[k::w]=g(q)
            d+=bytes(b)
    o=os.path.join(__import__('tempfile').gettempdir(),'lf_r.bin'); subprocess.check_call(['python3','-I',S+'core/sim/make_rom.py',R,n,o])
    print(os.path.basename(f),len(d),'same' if d==open(o,'rb').read() else 'DIFFERENT',[q.find('part').text for q in x.findall('rom') if q.get('index')=='1'],x.find('switches').get('default'))
