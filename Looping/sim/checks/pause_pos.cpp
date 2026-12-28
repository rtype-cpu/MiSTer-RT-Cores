// Pause at random moments and new H/V positions at random moments, as built (MAME_MODE=0).
// pause_pos image out frames stress [input script]
// Writes a log of everything the game does: sound board writes, sound samples, pictures (as sums),
// counted in game time, so that a run with stress=1 must give the same file as one with stress=0.
// Checks on the way that every line has one H pulse of 32 dots and every picture one V pulse of 8 lines.
#include "Vlooping_core.h"
#include "Vlooping_core___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <random>
static Vlooping_core *t;
static void tick(){ t->clk=1;t->eval();t->clk=0;t->eval(); }
int main(int c,char**v){
  int frames=atoi(v[3]),stress=atoi(v[4]); t=new Vlooping_core; auto*r=t->rootp;
  t->reset=1;t->p1=t->p2=0xff;t->dsw=0xd3;
  for(int i=0;i<20;i++)tick();
  FILE*f=fopen(v[1],"rb");std::vector<unsigned char>d(0xd020);if(fread(d.data(),1,d.size(),f)!=d.size())return 1;fclose(f);
  for(size_t i=0;i<d.size();i++){t->rom_a=i;t->rom_d=d[i];t->rom_we=1;tick();} t->rom_we=0;
  {bool a=t->vb;for(;;){tick();bool b=t->vb;if(b&&!a)break;a=b;}} t->reset=0;
  std::vector<std::pair<int,int>>in; size_t ip=0; if(c>5){FILE*g=fopen(v[5],"r");int a,b;while(fscanf(g,"%d %x",&a,&b)==2)in.push_back({a,b});fclose(g);}
  FILE*o=fopen(v[2],"w"); std::mt19937 rng(7);
  long gt=0,T=0,next_p=2000000,next_a=1500000; int fr=0,real=0,pauses=0,adj=0,combo=0;
  bool pvb=1,phs=0,pvs=0; unsigned sum=0; long hw=0,vw=0,hl=0,vl=0; int hn=0,vn=0; long hbad=0,vbad=0,lines=0,pics=0; bool phb=0;
  int aud=0; bool wrapped=false;
  while(fr<frames){
    if(stress){
      if(T==next_p){t->pause=!t->pause; pauses+=t->pause; next_p=T+(t->pause?rng()%6000000:rng()%(80*811008u))+1;}
      if(T==next_a){t->h_adj=combo&15;t->v_adj=combo>>4&15;combo=(combo+37)&255;adj++; next_a=T+rng()%3000000+1;}
    }
    tick();T++;
    bool run=!r->looping_core__DOT__halt;
    if(r->looping_core__DOT__ce_2m){gt++; if(++aud==1000){aud=0;fprintf(o,"%ld A %d\n",gt,(short)t->audio);}}
    if(r->looping_core__DOT__sound__DOT__wr_stb&&r->looping_core__DOT__sound__DOT__addr>=0x3c00)fprintf(o,"%ld S %04X %02X\n",gt,r->looping_core__DOT__sound__DOT__addr,r->looping_core__DOT__sound__DOT__dout);
    if(r->looping_core__DOT__main__DOT__wr_stb)fprintf(o,"%ld M %04X %02X\n",gt,r->looping_core__DOT__main__DOT__addr,r->looping_core__DOT__main__DOT__dout);
    if(r->looping_core__DOT__wdog)fprintf(o,"%ld WATCHDOG\n",gt);
    if(!t->ce_pix)continue;
    // sync
    hl++;vl++; if(t->hs)hw++; if(t->vs)vw++;
    if(phs&&!t->hs){ if(hw!=32&&real>1){hbad++;} hw=0; hn++; }
    if(pvs&&!t->vs){ if(vw!=8*384&&real>1){vbad++;} vw=0; vn++; }
    if(phb&&!t->hb){ if(hn!=1&&real>1)hbad++; hn=0;lines++; }
    phs=t->hs;pvs=t->vs;phb=t->hb;
    if(!t->hb&&!t->vb)sum=(sum*31)+(t->r<<16|t->g<<8|t->b);
    if(t->vb&&!pvb){ real++; pics++;
      if(run){fr++;fprintf(o,"%ld P %d %08X\n",gt,fr,sum); while(ip<in.size()&&in[ip].first<=fr)t->p1=in[ip++].second;}
      sum=0; }
    if(!t->vb&&pvb){ if(vn!=1&&real>1)vbad++; vn=0; }
    pvb=t->vb;
  }
  fclose(o); printf("%s stress=%d: %d game pictures, %ld shown, %d pauses, %d position changes, %ld lines, wrong H pulses %ld, wrong V pulses %ld\n",v[2],stress,fr,pics,pauses,adj,lines,hbad,vbad);
}
