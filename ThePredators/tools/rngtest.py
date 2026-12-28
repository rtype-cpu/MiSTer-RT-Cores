# rngtest.py <folder with the unzipped set> <new folder>: TEST program for comparing with MAME. The game draws its random numbers from one
# seed ($8652) in the idle loop and in the timer interrupt, so the order depends on the exact moment of every interrupt. Here the idle
# loop gets a value that depends only on the game's tick counter ($8626), the enemy movement and the rest have their own seeds,
# set again from the tick counter at every tick: how many numbers a tick uses depends on what the idle loop has decided by then.
import sys,shutil,os
s,o=sys.argv[1:3]; shutil.copytree(s,o,dirs_exist_ok=True)
d=bytearray(b for t in zip(*(open(f'{s}/{n}','rb').read() for n in ('u218.bin','u219.bin'))) for b in t)+bytearray(b for t in zip(*(open(f'{s}/{n}','rb').read() for n in ('u220.bin','u237.bin'))) for b in t)
def seed(a,b,v):
    n=0
    for i in range(a,b,2):
        if d[i:i+2]==b'\x86\x52': d[i:i+2]=v; n+=1
    assert n==7,n
assert d[0x4ec0:0x4f00]==b'\xff'*64
d[0x4ec0:0x4ec0+0x2c]=d[0xb556:0xb582]; seed(0x4ec0,0x4eec,b'\xff\xf2'); seed(0xb530,0xb556,b'\xff\xf2'); seed(0xb556,0xb582,b'\xff\xf4'); seed(0xb582,0xb5aa,b'\xff\xf4')
for a in (0xb864,0xb998,0xbaae):
    assert d[a:a+2]==b'\x61\x00' and (a+2+int.from_bytes(d[a+2:a+4],'big',signed=True))==0xb556
    d[a+2:a+4]=(0x4ec0-a-2).to_bytes(2,'big',signed=True)
for a in (0xb556,0xb582): # bne -> nop nop, move #$103,seed -> move $8626,seed
    assert d[a+4:a+6]==b'\x66\x00' and d[a+8:a+12]==b'\x31\xfc\x01\x03'
    d[a+4:a+8]=b'\x4e\x71\x4e\x71'; d[a+8:a+12]=b'\x31\xf8\x86\x26'
assert d[0x90d4:0x90d8]==b'\x52\x78\x86\x26' and d[0x4f00:0x4f20]==b'\xff'*32
d[0x90d4:0x90d8]=b'\x61\x00'+(0x4f00-0x90d6).to_bytes(2,'big',signed=True)           # bsr.w $4f00
d[0x4f00:0x4f12]=bytes.fromhex('52788626 31f886268652 31f88626fff2 4e75')                 # addq #1,tick; move tick,seed (two times); rts
for n,p in (('u218.bin',d[0:0x10000:2]),('u219.bin',d[1:0x10000:2]),('u220.bin',d[0x10000::2]),('u237.bin',d[0x10001::2])): open(f'{o}/{n}','wb').write(p)
