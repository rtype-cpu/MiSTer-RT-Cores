// SPDX-License-Identifier: GPL-3.0-or-later
// Small fast COP420 model with a reader that asks like Looping (US, set 4), to count resets over many hours.
// args: <image> <COP clock in kHz> <minutes> <0 = latched address, 1 = live address bus> <seed> [trace]
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
typedef unsigned char u8; u8 rom[1024],ram[64];
struct Cop{int pc=0,A=0,Br=0,Bd=0,C=0,Q=0,G=0,EN=0,D=0,sio=0,sa=0,sb=0,sc=0;bool skip=false,lbi=false,tf=false;long cyc=0;int in=0,gi=0;
 int L(){return EN&4?Q:0xff;}
 u8&M(){return ram[Br*16+Bd];}
 void push(int r){sc=sb;sb=sa;sa=r;} int pop(){int r=sa;sa=sb;sb=sc;return r;}
 void t(int n){for(;n--;){if((++cyc&1023)==0)tf=true;if(!(EN&1))sio=(sio<<1)&15;}}
 void step(){
  int p=pc,o=rom[p];int n=(p+1)&1023;bool two=(o==0x33||o==0x23||(o>=0x60&&o<=0x63)||(o>=0x68&&o<=0x6b));int o2=two?rom[n]:0; if(two)n=(n+1)&1023;
  bool isl=((o&0xc8)==0x08)||(o==0x33&&o2>=0x80&&o2<=0xbf);
  bool wl=lbi; 
  if(skip){skip=false;lbi=wl&&isl;pc=n;t(two?2:1);return;}
  if(isl&&wl){pc=n;t(two?2:1);return;}
  lbi=isl; pc=n; t((two||o==0xbf)?2:1);
  int hi=o>>4,lo=o&15,x;
  if(o>=0x80){
   if(o==0xbf){int a=(pc&0x300)|(A<<4)|M();Q=rom[a];sc=sb;return;}
   if(o==0xff){pc=(pc&0x300)|rom[(pc&0x300)|(A<<4)|M()];return;}
   int pg=p>>6; if(pg==2||pg==3){pc=(p&0x380)|(o&0x7f);return;}
   if(o>=0xc0){pc=(p&0x3c0)|(o&0x3f);return;}
   push(pc);pc=0x80|(o&0x3f);return;}
  if(hi<4){
   if(lo>=8){Br=hi;Bd=(lo+1)&15;return;}
   switch(lo){case 4:x=M();M()=A;A=x;Br^=hi;Bd=(Bd+1)&15;if(Bd==0)skip=true;return;case 5:A=M();Br^=hi;return;case 6:x=M();M()=A;A=x;Br^=hi;return;case 7:x=M();M()=A;A=x;Br^=hi;Bd=(Bd-1)&15;if(Bd==15)skip=true;return;}}
  switch(o){case 0:A=0;return;case 1:skip=!(M()&1);return;case 0x11:skip=!(M()&2);return;case 3:skip=!(M()&4);return;case 0x13:skip=!(M()&8);return;case 2:A^=M();return;
   case 0x12:x=A;A=Br;Br=x&3;return;case 0x10:A=(A^15)+M()+C;C=A>>4;A&=15;skip=C;return;case 0x20:skip=C;return;case 0x21:skip=A==M();return;case 0x22:C=1;return;case 0x32:C=0;return;
   case 0x30:A=A+M()+C;C=A>>4;A&=15;skip=C;return;case 0x31:A=(A+M())&15;return;
   case 0x40:A^=15;return;case 0x41:skip=tf;tf=false;return;case 0x42:M()&=~4;return;case 0x43:M()&=~8;return;case 0x44:return;case 0x45:M()&=~2;return;case 0x46:M()|=4;return;case 0x47:M()|=2;return;
   case 0x48:pc=pop();return;case 0x49:pc=pop();skip=true;return;case 0x4a:A=(A+10)&15;return;case 0x4b:M()|=8;return;case 0x4c:M()&=~1;return;case 0x4d:M()|=1;return;case 0x4e:A=Bd;return;case 0x4f:x=sio;sio=A;A=x;return;case 0x50:Bd=A;return;
   case 0x23:x=o2&63;if(o2<0x40)A=ram[x];else if(o2>=0x80&&o2<0xc0){int q=ram[x];ram[x]=A;A=q;}else goto bad;return;
   case 0x33:
    if(o2>=0x80&&o2<0xc0){Br=(o2>>4)&3;Bd=o2&15;return;}
    if((o2>>4)==5){G=o2&15;return;} if((o2>>4)==6){EN=o2&15;return;}
    switch(o2){case 1:skip=!(gi&G&1);return;case 0x11:skip=!(gi&2);return;case 3:skip=!(gi&4);return;case 0x13:skip=!(gi&8);return;case 0x21:skip=!gi;return;case 0x28:A=in;return;case 0x2a:A=gi;return;case 0x2c:M()=Q>>4;A=Q&15;return;case 0x2e:x=L();M()=x>>4;A=x&15;return;case 0x3a:G=M();return;case 0x3c:Q=(A<<4)|M();return;case 0x3e:D=Bd;return;}goto bad;}
  if(hi==5){A+=lo;skip=A>15;A&=15;return;}
  if(hi==7){M()=lo;Bd=(Bd+1)&15;return;}
  if(hi==6){int a=((o&3)<<8)|o2;if(o&8)push(pc);pc=a;return;}
  bad: printf("bad op %02X %02X at %03X\n",o,o2,p);exit(1);}
};
int main(int c,char**v){
 FILE*f=fopen(v[1],"rb");fseek(f,0xb800,0);if(fread(rom,1,1024,f)!=1024)return 1;
 double khz=atof(v[2]);double minutes=atof(v[3]);int mode=atoi(v[4]);std::mt19937 g(atoi(v[5]));bool tr=c>6;
 Cop t; double cps=khz*1000/16; double gap=c>7?atof(v[7]):-1;
 unsigned a=0xffff;int latch=0xff,pd=0;double T=minutes*60*cps,next=5*cps;int alt=0,run=0,last=-1;long reads=0,rs=0,bad=0;std::map<int,long>val;unsigned ok[]={0x61,0x67,0xb7,0xbf,0xdb,0xe1,0xf3,0xf7,0xfd,0xff};
 std::uniform_real_distribution<double>u(0,1);
 while(t.cyc<T){
  if(mode==1)a=g();
  if(t.cyc>=next){ if(mode!=1)a=~(alt?0x7002:0x7004); alt^=1;reads++;val[latch]++;bool k=false;for(auto x:ok)k|=x==(unsigned)latch;if(!k)bad++;
   if(latch==last)run++;else{run=1;last=latch;} if(run==11||!k){rs++;run=0;last=-1;} next+=(1.667+(gap>=0?gap:(u(g)<0.3?u(g)*8:u(g)*0.02)))*cps;}
  t.gi=(a>>3)&1;t.in=(((a>>4)&1)<<3)|(((a>>2)&1)<<2)|(((a>>1)&1)<<1);
  t.step(); int d=(t.D>>1)&1;if(d&&!pd){if(tr&&latch!=t.L())printf("%.4f %02X\n",t.cyc/cps,t.L());latch=t.L();}pd=d;
 }
 printf("mode %d %4.0f kHz: %.0f min, %ld reads, %ld resets (%ld bad values) |",mode,khz,minutes,reads,rs,bad);for(auto&p:val)printf(" %02X:%ld",p.first,p.second);puts("");
}
