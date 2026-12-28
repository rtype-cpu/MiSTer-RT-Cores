// The SDRAM side: download 10 MB, then random reads on every port at once.
#include "Vmem_chip.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c,char**v){auto*t=new Vmem_chip;srand(c>1?atoi(v[1]):1);std::vector<uint16_t>d(5<<20);for(auto&x:d)x=rand()>>4;
 long k=0;auto tick=[&]{for(int h=0;h<4;h++){t->clk2x=!(h&1);if(h==0)t->clk=1;if(h==2)t->clk=0;t->eval();}k++;};
 t->init=1;for(int i=0;i<20;i++)tick();t->init=0;for(int i=0;i<2000;i++)tick();
 size_t step=c>2?atoi(v[2]):1;long k0=k;for(size_t i=0;i<d.size();i+=step){t->dl_we=1;t->dl_addr=i*2;t->dl_data=d[i];tick();t->dl_we=0;do tick();while(t->dl_busy);}
 printf("download %.1f clocks a word\n",double(k-k0)/(d.size()/step));
 struct{int req=0;uint32_t a=0;uint32_t base,mask;long n=0,wait=0,t0=0;}p[5]={{},{},{},{},{}};uint32_t b[5]={0x100000,0x200000,0x400000,0,0x600000},m[5]={0x1ffff,0x3ffff,0x3ffff,0x1ffff,0x7ffff};
 long bad=0;int duty=c>3?atoi(v[3]):100;
 for(int i=0;i<400000;i++){
  bool ok[5]={(bool)t->fg_ok,(bool)t->bg_ok,(bool)t->ro_ok,(bool)t->prg_ok,(bool)t->sp_ok};uint64_t q[5]={t->tile_rd,t->tile_rd,t->tile_rd,t->prg_rd,t->sp_rd};
  for(int j=0;j<5;j++){auto&P=p[j];if(ok[j]){if(!P.req)bad++;uint64_t w=0;for(int h=3;h>=0;h--){size_t x=(b[j]>>1)+P.a*4+h;w=w<<16|(x%step?d[x/step*step]:d[x]);}
     if(step==1&&w!=q[j]){if(bad++<5)printf("port %d addr %x got %016lx want %016lx\n",j,P.a,q[j],w);}P.n++;P.wait+=k-P.t0;P.req=0;}
   if(!P.req&&!ok[j]&&rand()%100<duty){P.req=1;P.a=rand()&m[j];P.t0=k;}}
  // set after the edge, as registers do
  tick();t->fg_req=p[0].req;t->fg_ra=p[0].a;t->bg_req=p[1].req;t->bg_ra=p[1].a;t->ro_req=p[2].req;t->ro_ra=p[2].a;t->prg_req=p[3].req;t->prg_ra=p[3].a;t->sp_req=p[4].req;t->sp_ra=p[4].a;}
 const char*n[5]={"text","back","rot","prog","sprite"};long tot=0;for(int j=0;j<5;j++){printf("%s %ld reads, %.1f clocks each\n",n[j],p[j].n,p[j].n?double(p[j].wait)/p[j].n:0.);tot+=p[j].n;}
 printf("%.2f clocks a read, a refresh every %.2f us, protocol %s, wrong %ld: %s\n",400000./tot,k/48./t->refreshes,t->bad?"BAD":"ok",bad,bad||t->bad?"FAIL":"PASS");return bad||t->bad;}
