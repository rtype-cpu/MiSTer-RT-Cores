# SPDX-License-Identifier: GPL-3.0-or-later
# Random test program for the processor, as a ROM set for MAME and an image for the test bench.
# usage: seed looping.img looping.zip   (see README.md)
import random,sys,zipfile,os
rev=bytes(int(f'{i:08b}'[::-1],2) for i in range(256))
seed=int(sys.argv[1]); R=random.Random(seed)
rom=bytearray(0x3800); 
def w(a,v): rom[a]=v>>8&255; rom[a+1]=v&255
w(0,0x3800); w(2,0x100)
for i in range(16): w(0x40+4*i,0x3B00); w(0x42+4*i,0x80)       # XOP
w(0x80,0xC80B); w(0x82,0x3A02); w(0x84,0x0380)                  # mov R11,@3A02 ; rtwp
w(0x90,0x3B40); w(0x92,0x94); w(0x94,0x0380)                    # blwp vector
pc=0x100
def e(*v):
    global pc
    for x in v: w(pc,x&0xffff); pc+=2
val=lambda:R.choice([0,1,0xffff,0x8000,0x7fff,0x80,0xff,0x100,0xff00,R.getrandbits(16),R.getrandbits(16),R.getrandbits(16)])
def op(p,byte,dst=False):   # returns (6 bit field, extra words); emits set up of the pointer register p
    m=R.randrange(5); a=0x3900+R.randrange(0x7f)*2+(R.randrange(2) if byte else 0)
    if m==0: return R.randrange(1,10),[]
    if m==1: e(0x200|p,a); return 0x10|p,[]
    if m==2: e(0x200|p,a); return 0x30|p,[]
    if m==3: return 0x20,[a]
    o=R.choice([0,2,0x10,0xfffe,0x40]); e(0x200|p,a-o); return 0x20|p,[o]
e(0x02E0,0x3800)
for i in range(16): e(0x200|i,val()) if i not in(12,) else e(0x20c,0x200)
for a in range(0x3900,0x3A00,2): e(0x200,val(),0xC800,a)
kinds=0
while pc<0x3700:
    if 0x1760<=pc<0x2800: e(0x0460,0x2800); pc=0x2800
    k=R.randrange(14)
    for r in (R.randrange(1,10),R.randrange(1,10)): e(0x200|r,val())
    if k<=4:
        o=R.choice([4,5,6,7,8,9,10,11,12,13,14,15]); b=o&1
        s,sx=op(10,b); d,dx=op(13,b); e(o<<12|d<<6|s,*sx,*dx)
    elif k==5:
        s,sx=op(10,0); o=R.randrange(3); e((0x2000,0x2400,0x2800)[o]|R.randrange(1,10)<<6|s,*sx)
    elif k==6:
        s,sx=op(10,0); e(0x3800|R.randrange(1,9)<<6|s,*sx)
    elif k==7:
        s,sx=op(10,0); e(0x3C00|R.randrange(1,9)<<6|s,*sx)
    elif k==8:
        s,sx=op(10,0); o=R.choice([0x4C0,0x500,0x540,0x580,0x5C0,0x600,0x640,0x6C0,0x700,0x740]); e(o|s,*sx)
    elif k==9:
        if R.randrange(3)==0: e(0x200,val())
        e(R.choice([0x800,0x900,0xA00,0xB00])|R.randrange(16)<<4|R.randrange(1,10))
    elif k==10: e(R.choice([0x220,0x240,0x260,0x280])|R.randrange(1,10),val())
    elif k==11: e(0x1000|R.randrange(13)<<8|1, 0x0700|R.randrange(1,10))   # conditional jump over a SETO
    elif k==12:
        j=R.randrange(5)
        if j==0: e(0x2C00|R.randrange(16)<<6|0x20,0x3900+R.randrange(64)*2)
        if j==1: e(0x0420,0x90)
        if j==2: e(0x06A0,pc+4)                       # bl to the next
        if j==3: e(0x200|10,pc+6); e(0x045A)          # b *R10
        if j==4: e(0x200|1,0x0583); e(0x0481)         # x R1 = inc R3
    else: 
        n=R.randrange(16)
        if n==0 or n>8: s,sx=op(10,0)
        else: s,sx=op(10,1)
        j=R.randrange(8)
        if j<3: e(0x3000|n<<6|s,*sx)
        elif j<6: e(0x3400|n<<6|s,*sx)
        elif j==6: e(0x1F00|R.randrange(64))
        else: e(0x02A0|R.randrange(1,10)); e(0x02E0,0x3820); e(0x201,val()); e(0x02A2); e(0xC802,0x3A06); e(0x02E0,0x3800)
    e(0x02CE,0xC80E,0x3A00); e(0x0200|14,0) if 0 else None
    r=R.randrange(1,10); e(0xC800|r,0x3A04)
    kinds+=1
e(0x0300,0,0x10FD)
im=bytearray(open(sys.argv[2],'rb').read()); old=bytes(im[0x8000:0xb800]); im[0x8000:0xb800]=rom
open(f't{seed}.img','wb').write(im)
z=zipfile.ZipFile(sys.argv[3]); os.makedirs(f'r{seed}',exist_ok=True); n=0
o=zipfile.ZipFile(f'r{seed}/looping.zip','w')
for i in z.infolist():
    b=z.read(i); 
    if len(b)>=0x800:
        for bb,f in((b,lambda x:x),(b.translate(rev),lambda x:x.translate(rev))):
            k=old.find(bb)
            if k>=0: b=f(bytes(rom[k:k+len(b)])); n+=len(b); break
    if len(b)==4096:
        for h in(0,2048):
            for f in(lambda x:x,lambda x:x.translate(rev)):
                if f(b[h:h+2048])==old[:2048]: b=b[:h]+f(bytes(rom[:2048]))+b[h+2048:]; n+=2048
    o.writestr(i.filename,b)
o.close(); print('seed',seed,'tests',kinds,'patched',hex(n),'end',hex(pc))
