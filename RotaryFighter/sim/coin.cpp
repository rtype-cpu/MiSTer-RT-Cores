// coin <img> <game> <button 7 coin, 8 service> <raw 0/1>: presses of 0.02 to 2 s, credits after each
#include "Vcointop.h"
#include "Vcointop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c,char**v){auto*t=new Vcointop;auto*r=t->rootp;int g=atoi(v[2]),b=atoi(v[3]);
 t->game=g;t->raw=atoi(v[4]);t->sw=g==2?0x83:0x19;t->reset=1;t->joy=0;t->dl_wr=0;long T=0;auto tick=[&]{t->clk_sys=0;t->eval();t->clk_sys=1;t->eval();T++;};
 FILE*f=fopen(v[1],"rb");int x,a=0;while((x=fgetc(f))!=EOF){t->dl_wr=1;t->dl_addr=a++;t->dl_data=x;tick();}t->dl_wr=0;for(int i=0;i<1000;i++)tick();t->reset=0;
 auto cr=[&]{return g==2?r->cointop__DOT__board__DOT__wram[12]:r->cointop__DOT__board__DOT__vram[0xeb];};
 auto run=[&](double s){long n=s*40e6,p=0,first=-1,edges=0;static int o=0;for(long i=0;i<n;i++){tick();int q=b==7?t->pulse_c:t->pulse_s;p+=q;edges+=q&&!o;o=q;}return std::pair<long,long>(p,edges);};
 run(2.5);int old=cr();printf("%s button %s, %s: credits at start %02x\n",v[1],b==7?"Coin":"Service Coin",t->raw?"board alone":"with the core's pulse",old);
 double L[]={.02,.03,.05,.1,.2,.5,1,2};
 for(double s:L){t->joy=1u<<b;auto p=run(s);t->joy=0;auto q=run(.5);int n=cr();printf("  held %.2f s: board sees %ld press of %.3f s, credits %02x -> %02x\n",s,p.second+q.second,(p.first+q.first)/40e6,old,n);fflush(stdout);old=n;}
 t->joy=1u<<b;run(.03);t->joy=0;run(.17);t->joy=1u<<b;run(.03);t->joy=0;run(.5);printf("  two quick presses 0.2 s apart: credits %02x -> %02x\n",old,(int)cr());return 0;}
