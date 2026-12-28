. sim/j/lib.sh
mame og 11000 ROMS=romsp SCRIPT=/m/play/onegame.txt POKE=0xe801 BLINK=1840 DUMP=10 SHOTS=700,1000,2000,$(seq -s, 5600 200 11000)
python3 - <<'P'
S=163840; a=open('out/og.mem','rb'); p=None
for f in range(10,11001,10):
    a.seek((f//10-1)*S); d=a.read(65536); v=(d[0x37d],d[0x38d],d[0x38f],d[0x36f],d[0x361])
    if v[:4]!=p: print('picture',f,'coins',v[0],'credits',v[1],v[2],'36f',v[3])
    p=v[:4]
P
ls out/*.png | wc -l
