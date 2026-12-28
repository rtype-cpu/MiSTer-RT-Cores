. sim/j/lib.sh
mame cc 4700 ROMS=romsp SCRIPT=/m/play/one_mame.txt POKE=0xe801 BLINK=1840 DUMP=1
python3 - <<'P'
S=163840; a=open('out/cc.mem','rb'); p=None
for f in range(560,4700):
    a.seek((f-1)*S+0x35c); d=a.read(0x36)
    if p and d!=p: print(f,' '.join('%x:%02x>%02x'%(0x35c+i,p[i],d[i]) for i in range(0x36) if p[i]!=d[i] and 0x35c+i not in(0x36e,0x36f)))
    p=d
P
