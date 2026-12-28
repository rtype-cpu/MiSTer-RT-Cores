// Random instruction test: rtl/i8085.sv against a small model written from the data sheet (flag bits 1 and 5 as in MAME).
#include "Vi8085.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
typedef unsigned char u8; typedef unsigned short u16;
static u8 m1[65536], m2[65536];
struct C{ u8 r[8],f; u16 sp,pc; bool ie; int im; } c;
static int cy;
static u8 zsp(u8 v){ return (v&0x80)|(v?0:0x40)|(__builtin_parity(v)?0:4); }
static bool cond(int y){ int b[4]={0x40,1,4,0x80}; return !!(c.f&b[y>>1])==(y&1); }
static u16 rp(int p){ return p==3?c.sp:(c.r[p*2]<<8|c.r[p*2+1]); }
static void wrp(int p,u16 v){ if(p==3)c.sp=v; else{c.r[p*2]=v>>8;c.r[p*2+1]=v;} }
struct Ev{ int k; u16 a; u8 d; }; static std::vector<Ev> ev;
static void W(u16 a,u8 d){ m2[a]=d; ev.push_back({0,a,d}); }
static u8 iov(u8 p){ return p*37+11; }
static void push(u16 v){ W(--c.sp,v>>8); W(--c.sp,v); }
static u16 pop(){ u16 v=m2[c.sp]|m2[(u16)(c.sp+1)]<<8; c.sp+=2; return v; }
static u8 get(int x){ return x==6?m2[rp(2)]:c.r[x]; }
static void put(int y,u8 v){ if(y==6)W(rp(2),v); else c.r[y]=v; }
static void alu(int op,u8 v){ u8 a=c.r[7]; int cc=c.f&1,q=0; switch(op){
 case 0:q=a+v;break;case 1:q=a+v+cc;break;case 2:case 7:q=a-v;break;case 3:q=a-v-cc;break;case 4:q=a&v;break;case 5:q=a^v;break;case 6:q=a|v;}
 u8 h=(a^v^q)&16; c.f=zsp(q)|((q>>8)&1);
 if(op<2)c.f|=h; else if(op==4)c.f|=16; else if(op==2||op==3||op==7)c.f|=(h^16)|2; if(op!=7)c.r[7]=q; }
static void step(){ u8 o=m2[c.pc++]; int x=o&7,y=o>>3&7,p=y>>1; auto i8=[&]{return m2[c.pc++];}; auto i16=[&]{u16 v=m2[c.pc]|m2[(u16)(c.pc+1)]<<8;c.pc+=2;return v;};
 cy=4; u8&A=c.r[7];
 switch(o>>6){
 case 1: if(o==0x76){cy=5;return;} put(y,get(x)); cy=(x==6||y==6)?7:4; return;
 case 2: alu(y,get(x)); cy=x==6?7:4; return;
 case 0: switch(x){
  case 0: if(o==0x20){A=(c.im&7)|(c.ie?8:0);} if(o==0x30){ if(A&8)c.im=A&7; } return;
  case 1: if(!(y&1)){wrp(p,i16());cy=10;}else{int q=rp(2)+rp(p);c.f=(c.f&~1)|(q>>16&1);wrp(2,q);cy=10;} return;
  case 2:{u16 a; if(y<4){a=rp(p);cy=7;}else{a=i16();cy=y<6?16:13;} if(y==4){W(a,c.r[5]);W(a+1,c.r[4]);}else if(y==5){c.r[5]=m2[a];c.r[4]=m2[(u16)(a+1)];}else if(y&1)A=m2[a];else W(a,A);return;}
  case 3:{u16 v=rp(p)+((y&1)?-1:1);wrp(p,v);c.f=(c.f&~32)|(v==((y&1)?0xffff:0)?32:0);cy=6;return;}
  case 4:case 5:{u8 v=get(y),q=x==4?v+1:v-1;c.f=(c.f&1)|zsp(q)|(x==4?((v&15)==15?16:0):(((v&15)?16:0)|2));put(y,q);cy=y==6?10:4;return;}
  case 6:put(y,i8());cy=y==6?10:7;return;
  case 7:switch(y){case 0:A=A<<1|A>>7;c.f=(c.f&~1)|(A&1);break;case 1:c.f=(c.f&~1)|(A&1);A=A>>1|A<<7;break;
   case 2:{int t=c.f&1;c.f=(c.f&~1)|A>>7;A=A<<1|t;break;}case 3:{int t=c.f&1;c.f=(c.f&~1)|(A&1);A=A>>1|t<<7;break;}
   case 4:{u8 w=A;if((c.f&16)||(A&15)>9)w+=6;if((c.f&1)||A>0x99)w+=0x60;c.f=(c.f&0x23)|(A>0x99)|((A^w)&16)|zsp(w);A=w;break;}
   case 5:A=~A;break;case 6:c.f|=1;break;case 7:c.f^=1;}return;}
 case 3: switch(x){
  case 0:cy=6;if(cond(y)){c.pc=pop();cy=12;}return;
  case 1:if(!(y&1)){u16 v=pop();if(p==3){A=v>>8;c.f=v;}else wrp(p,v);cy=10;}else if(o==0xc9){c.pc=pop();cy=10;}else if(o==0xe9){c.pc=rp(2);cy=6;}else if(o==0xf9){c.sp=rp(2);cy=6;}return;
  case 2:{u16 a=i16();cy=7;if(cond(y)){c.pc=a;cy=10;}return;}
  case 3:if(o==0xc3){c.pc=i16();cy=10;}else if(o==0xd3){u8 q=i8();ev.push_back({1,(u16)(q<<8|q),A});cy=10;}else if(o==0xdb){A=iov(i8());cy=10;}
   else if(o==0xe3){u16 v=m2[c.sp]|m2[(u16)(c.sp+1)]<<8;W(c.sp+1,c.r[4]);W(c.sp,c.r[5]);wrp(2,v);cy=16;}else if(o==0xeb){u16 v=rp(1);wrp(1,rp(2));wrp(2,v);}else if(o==0xf3)c.ie=0;else if(o==0xfb)c.ie=1;return;
  case 4:{u16 a=i16();cy=9;if(cond(y)){push(c.pc);c.pc=a;cy=18;}return;}
  case 5:if(!(y&1)){push(p==3?(A<<8|c.f):rp(p));cy=12;}else if(o==0xcd){u16 a=i16();push(c.pc);c.pc=a;cy=18;}return;
  case 6:alu(y,i8());cy=7;return;
  case 7:push(c.pc);c.pc=y*8;cy=12;return;}}
}
int main(int argc,char**argv){ Verilated::commandArgs(argc,argv); Vi8085 t; long n=argc>1?atol(argv[1]):2000000; srand(5);
 long done=0; long hist[256]={0};
 for(int round=0;done<n;round++){
  auto clk=[&]{t.clk=0;t.eval();t.din=t.iord?iov(t.addr):m1[t.addr];t.eval();t.clk=1;t.eval();};
  static const u8 undoc[]={0x08,0x10,0x18,0x28,0x38,0xcb,0xd9,0xdd,0xed,0xfd,0x76};
  for(int i=0;i<65536;i++){u8 v;bool bad;do{v=rand()>>7;bad=false;for(u8 q:undoc)if(v==q)bad=true;}while(bad);m1[i]=m2[i]=v;}
  t.ce=1;t.rst=1;t.hold=0;t.trap=t.rst75=t.rst65=t.rst55=t.intr=t.sid=0;clk();clk();t.rst=0;
  memset(&c,0,sizeof c);c.im=7;
  int cyc=0; ev.clear(); size_t used=0; bool stop=false; std::vector<Ev> got;
  // run 3000 instructions, compare writes and lengths
  int expect=0; long inst=0; bool first=true;
  while(inst<3000&&!stop){
   // hold now and then
   if(rand()%50==0)t.hold=!t.hold;
   t.clk=0;t.eval();t.din=t.iord?iov(t.addr):m1[t.addr];t.eval();
   static int idle; idle=t.dbg_op?0:idle+1; if(idle>200&&m2[c.pc]==0x76){idle=0;break;} if(idle>2000){printf("stuck: round %d inst %ld last op %02X at %04X hold %d hlda %d addr %04X\n",round,inst,m2[c.pc],c.pc,t.hold,t.hlda,t.addr);return 1;} bool h=t.hlda; bool w=t.mwr_stb,io=t.iowr_stb;u16 a=t.addr;u8 d=t.dout;
   t.clk=1;t.eval(); if(!h)cyc++;
   if(w){m1[a]=d;got.push_back({0,a,d});} if(io)got.push_back({1,a,d});
   if(t.dbg_op){ // the opcode of the next instruction has been read (T3)
     if(!first){ u8 o=m2[c.pc]; bool u=false; for(u8 q:undoc)if(o==q)u=true; u16 pc0=c.pc;
       if(u){stop=true;break;}
       step(); hist[o]++; inst++; done++;
       if(cyc!=cy||got.size()!=ev.size()){printf("round %d op %02X at %04X: %d cycles, want %d; %zu/%zu writes\n",round,o,pc0,cyc,cy,got.size(),ev.size());return 1;}
       for(size_t i=0;i<ev.size();i++)if(got[i].k!=ev[i].k||got[i].a!=ev[i].a||got[i].d!=ev[i].d){printf("round %d op %02X at %04X: write %zu %04X=%02X want %04X=%02X\n",round,o,pc0,i,got[i].a,got[i].d,ev[i].a,ev[i].d);return 1;}
       got.clear();ev.clear();
     }
     first=false; cyc=0;
   }
  }
 }
 int miss=0;for(int o=0;o<256;o++)if(!hist[o]){printf(" %02X",o);miss++;} printf(" not run (%d)\n%ld instructions, all lengths and writes equal\n",miss,done);
}
