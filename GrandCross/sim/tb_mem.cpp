// The SDRAM side: download the 9 MB image, then random reads on every port at once.
//   tb_mem [seed] [step: load every nth word] [duty %]
#include "Vmem_chip.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c,char**v){auto*t=new Vmem_chip;srand(c>1?atoi(v[1]):1);std::vector<uint16_t>d(0x8a0000/2);for(auto&x:d)x=rand()>>4;
 long k=0;bool ph=0;auto half=[&]{t->clk2x=1;if(!ph)t->clk=1;t->eval();t->clk2x=0;if(ph)t->clk=0;ph=!ph;};   // one clk2x; clk rises with every other one
 auto fall=[&]{t->eval();};auto tick=[&]{half();fall();half();fall();k++;};
 t->init=1;for(int i=0;i<20;i++)tick();t->init=0;for(int i=0;i<12000;i++)tick();
 size_t step=c>2?atoi(v[2]):1;long k0=k,nw=0;for(size_t i=0;i<d.size();i+=step){t->dl_we=1;t->dl_addr=i*2;t->dl_data=d[i];tick();t->dl_we=0;do tick();while(t->dl_busy);nw++;}
 printf("download %.1f clocks a word\n",double(k-k0)/nw);
 enum{SND,FG,B0,B1,PRG,SP};const char*n[6]={"samples","text","back 0","back 1","program","sprites"};
 uint32_t b[6]={0x600000,0x880000,0x200000,0x300000,0,0x400000},m[6]={0x4ffff,0x3fff,0x1ffff,0x1ffff,0x3ffff,0x3ffff};
 struct{int req=0;uint32_t a=0;long n=0,wait=0,t0=0,max=0;}p[6];long bad=0,h=0;int duty=c>3?atoi(v[3]):100;const int N=800000;
 for(int i=0;i<N;i++){h++;bool slow=!ph;
  // values before the edge
  half();
  for(int j=0;j<6;j++){if(j!=PRG&&!slow)continue;auto&P=p[j];bool ok=j==SND?t->snd_ok:j==FG?t->fg_ok:j==B0?t->b0_ok:j==B1?t->b1_ok:j==PRG?t->prg_ok:t->sp_ok;uint64_t q=j==PRG?t->prg_rd:j==SP?t->sp_rd:t->tile_rd;
   if(P.req==2){P.req=0;}                       // the asker saw ok a clock ago and lets go now
   if(ok&&P.req==1){uint64_t w=0;for(int g=3;g>=0;g--)w=w<<16|d[(b[j]>>1)+P.a*4+g];if(step==1&&w!=q){if(bad++<5)printf("%s addr %x got %016lx want %016lx\n",n[j],P.a,q,w);}P.n++;long W=h-P.t0;P.wait+=W;if(W>P.max)P.max=W;P.req=2;}
   else if(ok&&P.req!=1&&P.req!=2)bad++;
   if(!P.req&&!ok&&rand()%100<duty){P.req=1;P.a=j==SND?(rand()&1?0x40000|(rand()&0xffff):rand()&0x3ffff):rand()&m[j];P.t0=h;}}
  // registered requests: out after the edge
  t->snd_req=p[SND].req!=0;t->snd_ra=p[SND].a;t->fg_req=p[FG].req!=0;t->fg_ra=p[FG].a;t->b0_req=p[B0].req!=0;t->b0_ra=p[B0].a;t->b0_bank=p[B0].a>>16;t->b1_req=p[B1].req!=0;t->b1_ra=p[B1].a;t->b1_bank=p[B1].a>>16;t->prg_req=p[PRG].req!=0;t->prg_ra=p[PRG].a;t->sp_req=p[SP].req!=0;t->sp_ra=p[SP].a;
  fall();}
 long tot=0;for(int j=0;j<6;j++){printf("%s %ld reads, %.1f fast clocks each, longest %ld\n",n[j],p[j].n,p[j].n?double(p[j].wait)/p[j].n:0.,p[j].max);tot+=p[j].n;}
 printf("%.2f fast clocks a read, a refresh every %.2f us, protocol %s, wrong %ld: %s\n",double(N)/tot,(k*2+h)/100.227/t->refreshes,t->bad?"BAD":"ok",bad,bad||t->bad?"FAIL":"PASS");return bad||t->bad;}
