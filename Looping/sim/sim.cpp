// Looping system simulation. Usage: sim image out frames [opts]
#include "Vlooping_core.h"
#include "Vlooping_core___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <map>
typedef Vlooping_core___024root R;
static Vlooping_core *t; static unsigned long long T=0;
static void tick(){ t->clk=1;t->eval();t->clk=0;t->eval();T++; }
int main(int c,char**v){
  std::string img=v[1],out=v[2]; int frames=atoi(v[3]);
  std::map<std::string,std::string> o; for(int i=4;i<c;i++){std::string s=v[i];auto p=s.find('=');o[s.substr(0,p)]=p==std::string::npos?"1":s.substr(p+1);}
  int trf=o.count("trace")?atoi(o["trace"].c_str()):0, shot=o.count("shot")?atoi(o["shot"].c_str()):0;
  int shot0=o.count("from")?atoi(o["from"].c_str()):0;
  t=new Vlooping_core; t->reset=1;t->pause=0;t->p1=0xff;t->p2=0xff;t->dsw=o.count("dsw")?strtol(o["dsw"].c_str(),0,16):0xd3;t->flip=o.count("flip");t->rom_we=0;t->h_adj=0;t->v_adj=0;
  for(int i=0;i<20;i++)tick();
  FILE*f=fopen(img.c_str(),"rb");std::vector<unsigned char>d(0xd020);if(fread(d.data(),1,d.size(),f)!=d.size())return 1;fclose(f);
  for(size_t i=0;i<d.size();i++){t->rom_a=i;t->rom_d=d[i];t->rom_we=1;tick();}
  t->rom_we=0; { bool a=t->vb; for(;;){tick(); bool b=t->vb; if(b&&!a)break; a=b;} } t->reset=0; // start with a vertical blank, as MAME does
  // input script: lines "frame p1hex"
  std::vector<std::pair<int,int>>in; if(o.count("in")){FILE*g=fopen(o["in"].c_str(),"r");int a,b;while(fscanf(g,"%d %x",&a,&b)==2)in.push_back({a,b});fclose(g);}
  FILE*m=trf?fopen((out+".M").c_str(),"w"):0,*a=trf?fopen((out+".A").c_str(),"w"):0;
  FILE*sp=o.count("speech")?fopen((out+".sp").c_str(),"wb"):0;
  FILE*ev=fopen((out+".ev").c_str(),"w");
  FILE*au=o.count("audio")?fopen((out+".au").c_str(),"wb"):0;
  R*r=t->rootp; std::vector<unsigned char>pic; int fr=0; bool pv=1,plb=1; size_t ip=0; int prot=-1,vl=-1;
  unsigned long long cm=0,ca=0; int aud=0;
  pic.reserve(256*224*3);
  while(fr<frames){
    tick();
    if(r->looping_core__DOT__ce_3m)cm++; if(r->looping_core__DOT__ce_2m)ca++;
    if(fr<trf){
      if(r->looping_core__DOT__main__DOT__dbg_inst)fprintf(m,"%04X %04X %04X %llu\n",r->looping_core__DOT__main__DOT__dbg_pc,r->looping_core__DOT__main__DOT__dbg_wp,r->looping_core__DOT__main__DOT__dbg_st,cm);
      if(r->looping_core__DOT__sound__DOT__dbg_inst)fprintf(a,"%04X %04X %04X %llu\n",r->looping_core__DOT__sound__DOT__dbg_pc,r->looping_core__DOT__sound__DOT__dbg_wp,r->looping_core__DOT__sound__DOT__dbg_st,ca);
    }
    if(r->looping_core__DOT__sound__DOT__wr_stb){int ad=r->looping_core__DOT__sound__DOT__addr; if(ad>=0x3c00&&!(ad&1)) fprintf(ev,"%d S %04X %02X\n",fr,ad,r->looping_core__DOT__sound__DOT__dout);}
    if(r->looping_core__DOT__snd_wr)fprintf(ev,"%d L %02X\n",fr,r->looping_core__DOT__latch);
    if(r->looping_core__DOT__wdog)fprintf(ev,"%d WATCHDOG\n",fr);
    if(r->looping_core__DOT__main__DOT__prot_latch!=prot){prot=r->looping_core__DOT__main__DOT__prot_latch;fprintf(ev,"%d P %02X\n",fr,prot);}
    if(sp&&r->looping_core__DOT__speech_smp){signed char q=(signed char)r->looping_core__DOT__speech;fwrite(&q,1,1,sp);}
    if(au&&++aud==1024){aud=0;short s=(short)t->audio;fwrite(&s,2,1,au);}
    if(t->ce_pix){
      if(!t->hb&&!t->vb){pic.push_back(t->r);pic.push_back(t->g);pic.push_back(t->b);}
      if(t->vb&&!pv){ // end of picture
        if(shot&&fr>=shot0&&((fr+2)%shot)==0&&pic.size()==256*224*3){char n[256];sprintf(n,"%s_%05d.ppm",out.c_str(),fr+2);FILE*p=fopen(n,"wb");fprintf(p,"P6 256 224 255\n");fwrite(pic.data(),1,pic.size(),p);fclose(p);}
        if(pic.size()!=256*224*3)fprintf(stderr,"frame %d size %zu\n",fr,pic.size());
        pic.clear();fr++; while(ip<in.size()&&in[ip].first<=fr)t->p1=in[ip++].second;
      }
      pv=t->vb;
    }
  }
  fclose(ev);if(sp)fclose(sp);if(m){fclose(m);fclose(a);}if(au)fclose(au); return 0;
}
