#include "Vsupertank.h"
#include "Vsupertank___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <map>
// usage: tb roms script frames out [key=val]
struct Ev{int f; int port; int mask; int down;};
#ifndef CLKF
#define CLKF 41580000
#endif
int main(int c,char**v){
  std::string dir=v[1]; int N=atoi(v[3]); std::string out=v[4];
  int dsw=0x02,vmode=1,irqv=0,flip=0,startv=256,startdiv=0,lag=0,trace=0,pcm=0,vdump=-1,skip=0;
  for(int i=5;i<c;i++){char*e=strchr(v[i],'=');int x=strtol(e+1,0,0);std::string k(v[i],e-v[i]);
    if(k=="dsw")dsw=x;if(k=="vmode")vmode=x;if(k=="irqv")irqv=x;if(k=="flip")flip=x;if(k=="lag")lag=x;if(k=="trace")trace=x;if(k=="pcm")pcm=x;if(k=="vdump")vdump=x;if(k=="skip")skip=x;if(k=="startv")startv=x;}
  std::vector<Ev> ev; if(FILE*f=fopen(v[2],"r")){char ln[200];while(fgets(ln,200,f)){Ev e;if(sscanf(ln,"%d %i %i %d",&e.f,&e.port,&e.mask,&e.down)==4)ev.push_back(e);}fclose(f);}
  auto*t=new Vsupertank; auto*r=t->rootp;
  auto rd=[&](const char*n){std::vector<unsigned char>b;FILE*f=fopen((dir+"/"+n).c_str(),"rb");int ch;while((ch=fgetc(f))!=EOF)b.push_back(ch);fclose(f);return b;};
  std::vector<unsigned char> dl;for(auto n:{"supertan.2d","supertnk.3d","supertnk.4d","supertnk.8d","supertnk.9d","supertnk.clr"}){auto b=rd(n);dl.insert(dl.end(),b.begin(),b.end());}
  t->reset=1;t->pause_req=0;t->joys=0xff;t->inputs_raw=0xff;t->dsw=dsw;t->vmode=vmode;t->irq_vbl=irqv;t->flip=flip;t->hpos=0;t->vpos=0;t->dl_wr=0;
  t->clk=0;t->eval();
  auto tick=[&]{t->clk=1;t->eval();t->clk=0;t->eval();};
  for(size_t i=0;i<dl.size();i++){t->dl_wr=1;t->dl_addr=i;t->dl_data=dl[i];tick();}
  t->dl_wr=0;
  // release reset at the wanted scan position
  while(!(r->supertank__DOT__v==startv&&r->supertank__DOT__h==0&&r->supertank__DOT__div%8==(CLKF==41580000?1:2)))tick();
  fprintf(stderr,"start\n");  t->reset=0;
  FILE*fo=fopen((out+".vram").c_str(),"wb"),*fa=fopen((out+".ay").c_str(),"w"),*ft=trace?fopen((out+".trc").c_str(),"w"):0,*fp=pcm?fopen((out+".pcm").c_str(),"wb"):0,*fv=fopen((out+".vid").c_str(),"wb"),*fr=fopen((out+".ram").c_str(),"wb");
  long long cyc=0;int fr_n=0;int ay=0;int pv=0,ph=0;long long pcmacc=0;std::vector<unsigned char>vid;long long lasths=0,hsl=0,vsl=0;int ntr=0;int pvs=0;
  while(fr_n<N){
    tick();cyc++;
    if(t->dbg_ay_a)ay=t->dbg_dout;
    if(t->dbg_ay_d)fprintf(fa,"%d %02x %02x %lld\n",fr_n,ay,t->dbg_dout,cyc);
    if(ft&&t->dbg_fetch&&ntr<trace){ntr++;fprintf(ft,"%04x %04x %04x %04x\n",t->dbg_pc,t->dbg_ir,t->dbg_wp,t->dbg_st);}
    if(fp){pcmacc+=48000;if(pcmacc>=CLKF){pcmacc-=CLKF;short s=t->snd;fwrite(&s,2,1,fp);}}
    if(t->ce_pix){
      if(fr_n<=vdump&&fr_n>=vdump-1&&!t->hblank&&!t->vblank&&1)vid.push_back(t->rgb);
      if(t->hsync&&!ph){hsl=cyc-lasths;lasths=cyc;}ph=t->hsync;
      if(t->vsync&&!pvs){if(fr_n<5)printf("frame clocks %lld line clocks %lld\n",cyc-vsl,hsl);vsl=cyc;}pvs=t->vsync;
      if(t->vblank&&!pv){
        // frame boundary
        if(fr_n>=skip){
        unsigned char b[8192*3];for(int i=0;i<8192;i++){b[i]=r->supertank__DOT__vram0__DOT__mem[i];b[8192+i]=r->supertank__DOT__vram1__DOT__mem[i];b[16384+i]=r->supertank__DOT__vram2__DOT__mem[i];}
        fwrite(b,1,sizeof b,fo);
        for(int i=0;i<1024;i++)fputc(r->supertank__DOT__ram__DOT__mem[i],fr);}
        fr_n++;
        if(vdump>=0&&fr_n==vdump+1){fwrite(vid.data(),1,vid.size(),fv);}
        for(auto&e:ev)if(e.f+lag==fr_n){unsigned char x=e.port?t->inputs_raw:t->joys;x=e.down?(x&~e.mask):(x|e.mask);if(e.port)t->inputs_raw=x;else t->joys=x;}
      }
      pv=t->vblank;
    }
  }
  fclose(fo);fclose(fa);fclose(fr);fclose(fv);if(ft)fclose(ft);if(fp)fclose(fp);
}
