import sys
rom=open(sys.argv[1],'rb').read()
def op(pc):
    o=rom[pc];n=rom[(pc+1)&0xfff];h=o>>4;l=o&15;r='R%d'%(o&7);ri='@R%d'%(o&1)
    pg=(pc+2)&0xf00 if True else 0
    j='%03x'%(((pc+1)&0xf00)|n)
    alu={0x4:'ORL',0x5:'ANL',0x6:'ADD',0x7:'ADDC',0xd:'XRL',0xf:'MOV',0x2:'XCH'}
    if l==4: return ('JMP %s%03x' if not h&1 else 'CALL %s%03x')%('',((o&0xe0)<<3)|n),2
    if l>=8 and h in alu: return '%s A,%s'%(alu[h],r),1
    if l in(0,1) and h in alu: return '%s A,%s'%(alu[h],ri),1
    if l>=8 and h in(1,0xa,0xb,0xc,0xe):
        if h==1:return 'INC '+r,1
        if h==0xa:return 'MOV %s,A'%r,1
        if h==0xb:return 'MOV %s,#%02x'%(r,n),2
        if h==0xc:return 'DEC '+r,1
        return 'DJNZ %s,%s'%(r,j),2
    if l in(0,1):
        if h==1:return 'INC '+ri,1
        if h==3:return 'XCHD A,'+ri,1
        if h==8:return 'MOVX A,'+ri,1
        if h==9:return 'MOVX %s,A'%ri,1
        if h==0xa:return 'MOV %s,A'%ri,1
        if h==0xb:return 'MOV %s,#%02x'%(ri,n),2
    if l==2 and h&1: return 'JB%d %s'%(h>>1,j),2
    if l==6:
        d={1:'JTF',2:'JNT0',3:'JT0',4:'JNT1',5:'JT1',7:'JF1',8:'JNI',9:'JNZ',0xb:'JF0',0xc:'JZ',0xe:'JNC',0xf:'JC'}
        if h in d:return d[h]+' '+j,2
    if l==3:
        d={0:'ADD A,#%02x',1:'ADDC A,#%02x',2:'MOV A,#%02x',4:'ORL A,#%02x',5:'ANL A,#%02x',9:'RETR%.0s',8:'RET%.0s',0xa:'MOVP A,@A%.0s',0xb:'JMPP @A%.0s',0xd:'XRL A,#%02x',0xe:'MOVP3 A,@A%.0s'}
        if h in d:return d[h]%n,1 if h in(8,9,0xa,0xb,0xe) else 2
    if l>=12 and h in(0,3,8,9):return {0:'MOVD A,P%d',3:'MOVD P%d,A',8:'ORLD P%d,A',9:'ANLD P%d,A'}[h]%(4+(o&3)),1
    s={0:'NOP',7:'DEC A',0x17:'INC A',0x27:'CLR A',0x37:'CPL A',0x47:'SWAP A',0x57:'DA A',0x67:'RRC A',0x77:'RR A',0x97:'CLR C',0xa7:'CPL C',0xe7:'RL A',0xf7:'RLC A',0x85:'CLR F0',0x95:'CPL F0',0xa5:'CLR F1',0xb5:'CPL F1',0x42:'MOV A,T',0x62:'MOV T,A',0x45:'STRT CNT',0x55:'STRT T',0x65:'STOP TCNT',0x05:'EN I',0x15:'DIS I',0x25:'EN TCNTI',0x35:'DIS TCNTI',0xc5:'SEL RB0',0xd5:'SEL RB1',0xe5:'SEL MB0',0xf5:'SEL MB1',0xc7:'MOV A,PSW',0xd7:'MOV PSW,A',9:'IN A,P1',10:'IN A,P2',0x39:'OUTL P1,A',0x3a:'OUTL P2,A',8:'INS A,BUS',2:'OUTL BUS,A',0x75:'ENT0 CLK'}
    if o in s:return s[o],1
    if o in(0x89,0x8a,0x88,0x99,0x9a,0x98):return ('ORL' if h==8 else 'ANL')+' %s,#%02x'%({9:'P1',10:'P2',8:'BUS'}[l],n),2
    return '?? %02x'%o,1
# reachable only
import re
todo=[0,3,7];seen={}
while todo:
    p=todo.pop()
    while p<4096 and p not in seen:
        t,k=op(p);seen[p]=(t,k)
        m=re.search(r'\b([0-9a-f]{3})$',t)
        if m and re.match(r'J|CALL|DJNZ',t):todo.append(int(m[1],16))
        if t.startswith(('JMP','RET','JMPP','??')):break
        p+=k
prev=None
for p in sorted(seen):
    if prev is not None and p!=prev:print()
    print('%03x  %s'%(p,seen[p][0]));prev=p+seen[p][1]
