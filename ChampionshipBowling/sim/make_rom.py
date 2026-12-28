# make_rom.py zip out [set]: the ROM file in the order of the .mra
import zipfile,sys
z=zipfile.ZipFile(sys.argv[1]); a=len(sys.argv)>3 and sys.argv[3]=='champbwla'
r=lambda n:z.read(n)
o=r('champbwla/ab_v1.12.u1' if a else 'ab001001.u1')+r('ab001008.u26')+r('ab001009.u27')+b'\xff'*0x400+r('champbwla/champbwla.nv' if a else 'champbwl.nv')
for n in ('ab001007.u22','ab001006.u15','ab001005.u9','ab001004.u7','ab002002.2-2','ab003002.3-2','ab002003.2-3','ab003003.3-3'): o+=r(n)
assert len(o)==0x191000; open(sys.argv[2],'wb').write(o)
