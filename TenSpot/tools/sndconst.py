#!/usr/bin/env python3
"""Works out the numbers of rtl/sound.sv from the parts on the Galaxian drawing -> rtl/sound_const.vh
 voltages: signed, 20 bits behind the point. factors: 18 bit unsigned, 17 bits behind the point unless said"""
from math import *
FS=192000.0; dt=1/FS
V=lambda v:int(round(v*(1<<20)))
K=lambda k:int(round(k*(1<<17)))
par=lambda *r:1/sum(1/x for x in r)
e=lambda rc:1-exp(-dt/rc)
o=[]
def p(n,v,w=18): o.append(f"localparam signed [{w-1}:0] {n} = {'-' if v<0 else ''}{w}'sd{abs(v)};")
k=1e3; u=1e-6
R=dict(r15=100*k,r16=220*k,r17=470*k,r18=1000*k,r19=330*k,r20=15*k,r21=100*k)
# background: a voltage from latch 9M sets the charging current of 555 9R
lad=[R['r18'],R['r17'],R['r16'],R['r15']]; gt=sum(1/x for x in lad)+1/R['r20']+1/R['r19']
inc=[];lim=[]
for i in range(16):
    v=(4.4/R['r20']+sum((4.0/lad[b]) for b in range(4) if i>>b&1))/gt
    inc.append(V(256*max(0,(5-(v+0.7))/R['r21'])*dt/(1*u))); lim.append(V(v+0.7))
o.append("function [15:0] bg_inc(input [3:0] n); case (n) "+' '.join(f"4'd{i}: bg_inc = 16'd{x};" for i,x in enumerate(inc))+" endcase endfunction")
print('limits',[x/(1<<20) for x in lim],'freq',[x/(1<<28)*FS/(5/3) for x in inc])
p('BG_TOP',V(10/3),25); p('BG_BOT',V(5/3),25)
p('CV_GAIN',int(round(10*k/par(47*k,47*k,10*k)*(1<<16)))); p('CV_OFS',V(5*10*k/(47*k)),25)
for n,(a,b,c) in enumerate(((100*k,470*k,.01*u),(100*k,330*k,.01*u),(100*k,220*k,.01*u))): p(f'V{n}_UP',K(e((a+b)*c))*8,21); p(f'V{n}_DN',K(e(b*c))*8,21)
p('V_5',V(5.0),25); p('BG_ON',V(4.5/3),25); p('BG_LP',K(e(par(10*k,10*k,10*k)*.1*u)))
# tone mixer. weights are per clock, 192 clocks in a sample
for s in range(4):
    g=[1/(33*k),1/(22*k)+(1/(32*k) if s&1 else 0)*0,0]
    # MAME: the 4066 path is a resistor R49 (10k) in series with nothing, R52 (15k) likewise
    ga=1/(33*k); gc=1/(22*k)+(1/(10*k) if s&1 else 0); gd=(1/(15*k) if s&2 else 0); gb=1/(5.1*k); S=ga+gc+gd+gb
    o.append(f"// volume {s}: {4*ga/S:.4f} {4*gc/S:.4f} {4*gd/S:.4f} V, background {gb/S:.4f}")
    p(f'TA{s}',V(4*ga/S)//192,18); p(f'TC{s}',V(4*gc/S)//192,18); p(f'TD{s}',V(4*gd/S)//192,18); p(f'TB{s}',K(gb/S))
# explosion
p('HIT_V',V(3.3),25); p('HIT_K',int(round(e((150+22)*k*2.2*u)*(1<<24)))); 
r1=150*k;r2=22*k;rf=470*k;c1=c2=.01*u; rt=par(r1,r2)
fc=1/(2*pi*sqrt(rt*rf*c1*c2)); d=(c1+c2)/sqrt(rf/rt*c1*c2); g=-rf/rt*c2/(c1+c2)
wc=FS*2*tan(pi*fc/FS); T=2*FS; den=T*T+d*wc*T+wc*wc
a1=2*(-T*T+wc*wc)/den; a2=(T*T-d*wc*T+wc*wc)/den; b0=d*wc*T/den*g*rt/r1
print('band pass',fc,'Hz d',d,'gain',g*rt/r1,'a1',a1,'a2',a2,'b0',b0)
# y = b0 (x - x2) - a1 y1 - a2 y2  ->  y = y1 + (y1-y2)*(1-A) - B*y1 + b0*(x-x2), with 1-A = a2, B = 1+a1+a2
p('BP_D',int(round((1-a2)*(1<<20))),18); p('BP_W',int(round((1+a1+a2)*(1<<24))),18); p('BP_G',int(round(-b0*(1<<20))),18)
p('BP_LO',V(-2.0),25); p('BP_HI',V(1.5),25)
# shot
p('F_RC',int(round(e(2.2*k*47*u)*(1<<24)))); p('F_4V',V(4.0),25); rp=par(10*k,2.2*k); p('F_NOISE',V(4*rp/(10*k)),25); p('F_MIX',K(rp/(2.2*k)))
p('F_UP',K(e(32*k*.01*u))*8,21); p('F_DN',K(e(22*k*.01*u))*8,21); p('F_QTR',V(.25),25); p('F_CAP',int(round(e(100*k*1*u)*(1<<24))))
# end mixer
S=1/(5.1*k)+1/(1.32*k)+1/(2.2*k)+1/(10*k)
p('M_T',K(1/(5.1*k)/S)); p('M_H',K(1/(1.32*k)/S)); p('M_F',K(1/(2.2*k)/S)); p('M_FC',K(e(par(2.2*k,10*k)*.01*u))); p('M_AC',int(round(e(100*k*.1*u)*(1<<24))))
open('core/rtl/sound_const.vh','w').write("// made by tools/sndconst.py from the values of the parts\n"+'\n'.join(o)+'\n')
