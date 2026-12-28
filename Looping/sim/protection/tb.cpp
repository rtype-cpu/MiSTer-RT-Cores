// Runs the CPU board alone (CPU, ROM, RAM, COP420) to watch the protection for many minutes.
// Usage: tb <image> <minutes> <COP phase 0-15> [input script, repeated] [COP clock in kHz] [log]
#include "Vlooping_main.h"
#include "Vlooping_main___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <vector>
int main(int c,char**v){
  setvbuf(stdout,0,_IOLBF,0);
  Vlooping_main*t=new Vlooping_main; auto r=t->rootp;
  std::vector<unsigned char>d(0xd020); FILE*f=fopen(v[1],"rb"); if(!f||fread(d.data(),1,d.size(),f)!=d.size())return 1; fclose(f);
  long frames=atof(v[2])*60*60.606; int ph=atoi(v[3]);
  std::vector<std::pair<int,int>>in; double cop=c>5?atof(v[5]):750; bool log=c>6; double ca=ph*12000./16;
  if(c>4){f=fopen(v[4],"r");int a,b;while(fscanf(f,"%d %x",&a,&b)==2)in.push_back({a,b});fclose(f);}
  auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();};
  t->p1=t->p2=0xff;t->dsw=0xd3;t->reset=1;t->ce_3m=t->ce_cop=0;t->cpu_blank=1;t->vbl_irq=0;t->rom_we=t->cop_we=0;
  for(int i=0;i<0x8000;i++){t->rom_a=i;t->rom_d=d[i];t->rom_we=1;tick();} t->rom_we=0;
  for(int i=0;i<0x400;i++){t->rom_a=i;t->rom_d=d[0xb800+i];t->cop_we=1;tick();} t->cop_we=0;
  for(int i=0;i<2000;i++){t->ce_cop=(i&15)==0;tick();}
  t->reset=0; size_t ip=0; long base=0; std::map<int,long>val,hist; long reads=0,jumps=0,wd=0,run=0,maxrun=0; int trap=strstr(v[1],"loopinguc")?0x32ba:0x3360, last=-1,pr=0,boots=0,wdt=0;
  for(long fr=0;fr<frames;fr++){
    if(!in.empty()&&fr&&fr%(in.back().first+120)==0){ip=0;base=fr;}
    while(ip<in.size()&&in[ip].first<=fr-base)t->p1=in[ip++].second;
    for(int n=0;n<49500;n++){                    // one picture in 3 MHz steps, starts with the vertical blank
      double ln=n/187.5; double h=ln-(int)ln; t->cpu_blank=ln<40||h>=256./384;
      for(int k=0;k<4;k++){
        t->vbl_irq=n==0&&k==0; t->ce_3m=k==3; ca+=cop; t->ce_cop=ca>=12000; if(t->ce_cop)ca-=12000; tick();
        wdt|=t->wdog_reset;
        if(r->looping_main__DOT__dbg_inst){int pc=r->looping_main__DOT__dbg_pc;
          if(pc==trap){jumps++; if(jumps<20)printf("%.1f s: at %04X, latch %02X\n",fr/60.606,pc,r->looping_main__DOT__prot_latch);}}
        int rd=r->looping_main__DOT__rd&&r->looping_main__DOT__cs_prot;
        if(rd&&!pr){reads++;int q=r->looping_main__DOT__prot_latch;val[q]++; if(q==last)run++;else run=0; if(run>maxrun)maxrun=run; hist[run+1]++; if(log)printf("%.3f %04X %02X\n",(fr+n/49500.)/60.606,r->looping_main__DOT__addr,q); last=q;}
        pr=rd;
      }
    }
    if(wdt){wd++;wdt=0;printf("%.1f s: watchdog\n",fr/60.606);}
  }
  printf("%s phase %d: %.1f minutes, %ld protection reads, longest run of equal values %ld, reset jumps %ld, watchdog %ld\n",v[1],ph,frames/60.606/60,reads,maxrun+1,jumps,wd);
  for(auto&p:val)printf(" %02X:%ld",p.first,p.second); puts("\n equal values in a row:"); for(auto&p:hist)printf(" %d:%ld",p.first,p.second); puts("");
}
