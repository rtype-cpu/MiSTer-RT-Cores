// tb <lst> <script> <passes> <out> [shots: pass,pass,..] [opts: b h f s]
#include "Vtb_top.h"
#include "Vtb_top___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <string>
#include <set>
#include <fstream>
#include <sstream>
double sc_time_stamp(){return 0;}
int main(int c,char**v){
  auto*t=new Vtb_top; std::string lst; {std::ifstream f(v[1],std::ios::binary); std::stringstream s; s<<f.rdbuf(); lst=s.str();}
  struct S{long p;unsigned sr,coin;}; std::vector<S> sc; {std::ifstream f(v[2]); S s; while(f>>s.p>>s.sr>>s.coin) sc.push_back(s);}
  bool FAST=true; long passes=atol(v[3]); long slow=c>7?atol(v[7]):passes; // turbo until this pass
 std::string on=v[4]; FILE*o=fopen(v[4],"w");
  std::set<long> shots; std::string opt=c>6?v[6]:""; if(c>5){std::stringstream s(v[5]); std::string x; while(getline(s,x,',')) if(x.size()) shots.insert(atol(x.c_str()));}
  bool dump=opt.find('d')!=std::string::npos; FILE*df=dump?fopen((on+".pts").c_str(),"w"):0;
  t->big_text=opt.find('b')!=std::string::npos; t->horizontal=opt.find('h')!=std::string::npos; t->flip=opt.find('f')!=std::string::npos; t->fill=opt.find('s')!=std::string::npos;
  struct J{double ms;unsigned a,b,d;}; std::vector<J> js; size_t ji=0; if(opt.find('J')!=std::string::npos){t->use_joy=1; std::ifstream f(v[2]); std::string l; while(getline(f,l)){J j; if(sscanf(l.c_str(),"%lf %x %x %x",&j.ms,&j.a,&j.b,&j.d)==4) js.push_back(j);} }
  t->updown=opt.find('u')!=std::string::npos; t->both=opt.find('c')!=std::string::npos; double endms=js.size()?js.back().ms:0; int og0=-1,og1=-1,ogo=-1;
  bool rp=opt.find('P')!=std::string::npos; unsigned rs=12345+slow*7; auto rnd=[&]{rs=rs*1103515245u+12345u;return (rs>>8)&0xffffff;}; long pnext=0,npause=0,pcyc=0;
  long cyc=0; auto k=[&]{t->clk=0;t->eval();t->clk=1;t->eval();cyc++;};
  t->reset=1; for(int i=0;i<10;i++)k(); t->load=1; k();k(); while(t->load_wait)k();
  for(unsigned char ch:lst){t->load_data=ch;t->load_wr=1;k();t->load_wr=0;k();} k(); t->load=0; k(); 
  struct Rm{Vtb_top*t;unsigned short operator[](int i)const{return t->rootp->tb_top__DOT__board__DOT__ram_h[i]<<8|t->rootp->tb_top__DOT__board__DOT__ram_l[i];}} ram{t}; 
  for(int i=0;i<10;i++)k(); t->reset=0; cyc=0;
  long pass=0; size_t si=0; unsigned h=0,n=0,np=0; long t0=0; bool ov=false;
  long lasthalt=0; std::vector<unsigned char> img; int wx=0; bool cap=false; int state=0; long shotpass=0; bool ohb=true,ovb=true; long frames=0,lines=0; long fr0=0; 
  long hs_last=0,vs_last=0; bool ohs=0,ovs=0; long hsp=0,vsp=0; long pagec=0,npts=0;
  // monitor (option M): restarts, lost clock interrupts, hits, sync lengths
  bool M=opt.find('M')!=std::string::npos; unsigned oi=0; long starts=0,pdown=0,ticks=0,lost=0,lostff=0,shot[2]={0,0},clash=0,crash[2]={0,0},odead=0,games=0,hbad=0,vbad=0,longst=0,ovf=0,coinp=0,torps=0,lh=-1,lv=-1,lhF=0,done_n=0,nexts=0; bool mhs=0,mvs=0,oov=0,ocl=false; int ogm=0,oc=0; double mxs=0;
  auto at=[&]{return cyc/39583333.0;};
  auto sum=[&](const char*w){printf("%s %.1f s, step %ld: pictures %ld, restarts %ld, power-down %ld, ticks %ld, lost ticks %ld, games started %ld, coins %ld, torpedoes %ld, torpedo hits on ship 1 %ld, on ship 2 %ld, clashes %ld, into sun or edge %ld %ld, other deaths %ld, wrong lines %ld, wrong pictures %ld, queue overflows %ld, steps over two periods %ld, longest step %.1f ms\n",w,at(),pass,done_n,starts-1,pdown,ticks,lost,games,coinp,torps,shot[0],shot[1],clash,crash[0],crash[1],odead,hbad,vbad,ovf,longst,mxs);fflush(stdout);};
  while(pass<passes){
    FAST=pass<slow; t->turbo=FAST;
    if(FAST) t->mains_x=(cyc%1500)==0;
    k();
    if(!FAST&&pass>slow+3&&t->overflow&&!ov){ov=true;fprintf(stderr,"QUEUE OVERFLOW pass %ld\n",pass);}
    if(rp&&!FAST){ if(!pnext)pnext=cyc+rnd()%2000000; if(cyc>=pnext){ t->pause=!t->pause; if(t->pause)npause++; pnext=cyc+(t->pause?rnd()%1200000:1+rnd()%3500000);} if(t->pause)pcyc++; }
    if(t->pt)npts++;
    if(M){
      unsigned i=t->ipc; if(i!=oi){ if(i==0500){starts++; if(starts>1)printf("RESTART at %.3f s step %ld from %o\n",at(),pass,oi);} if(i==0544){pdown++;printf("POWER DOWN at %.3f s step %ld\n",at(),pass);} if(i==02770)torps++; if(i==04672)ocl=true; }
      if(t->tick&&t->lks_ie){ticks++; if(t->irq){lost++; printf("LOST TICK at %.3f s step %ld, in %o\n",at(),pass,i);}}
      if(t->mw&&(t->ma==011750||t->ma==011752)&&t->md==0xffff){ int s=(t->ma-011750)/2; const char*w=0;
        if(i==04672){clash++;w="clash";} else if(i==04700)w=0; else if(i==04706){ if(ocl)ocl=false; else {shot[s]++;w="torpedo hit";} } else if(i==02732){crash[s]++;w="sun or edge";} else {odead++;w="other";}
        if(w)printf("%.2f s step %ld: ship %d %s (%o)\n",at(),pass,s+1,w,i); }
      if(t->mw&&t->ma==013216){int g=(short)t->md; if((g!=0)!=(ogm!=0)){ if(g)games++; ogm=g; }}
      int cb=t->coin_t&0x303; for(int b:{1,2,0x100,0x200}) if((cb&b)&&!(oc&b))coinp++; oc=cb;
      if(t->done)done_n++; if(t->overflow&&!oov)ovf++; oov=t->overflow;
      if(!FAST){ if(t->hsync&&!mhs){if(lh>=0&&cyc-lh!=2496)hbad++;lh=cyc;} mhs=t->hsync; if(t->vsync&&!mvs){if(lv>=0&&cyc-lv!=658944)vbad++;lv=cyc;} mvs=t->vsync; }
      oi=i; if(cyc>=nexts){sum("---");nexts+=39583333L*30;}
    }
    if(js.size()){ double ms=cyc/39583.333; while(ji<js.size()&&js[ji].ms<=ms){t->joy1=js[ji].a;t->joy2=js[ji].b;t->dip=js[ji].d;ji++;}
      int g0=ram[011710/2],g1=ram[011712/2],go=(short)ram[013216/2]; if(g0!=og0||g1!=og1||go!=ogo){printf("%.1f ms games left %d %d, game on %d\n",ms,g0,g1,go);og0=g0;og1=g1;ogo=go;}
      if(ms>=endms)break; }
    if(t->mw && t->ma==0476){
      unsigned rh=0; if(pass%50==0) for(int i=5;i<4096;i++) if(i!=158) rh=rh*31u+ram[i];
      if(M&&pass){double st=(cyc-t0)/39583.333; if(st>mxs)mxs=st; if(!FAST&&cyc-t0>2*658944*1.02){longst++;printf("LONG STEP %.1f ms at %.3f s step %ld\n",st,at(),pass);}}
      fprintf(o,"%ld %u %08x %08x %ld\n",pass,n,h,rh,FAST?0:(cyc-t0)); t0=cyc; pass++; h=0;n=0;
      while(si<sc.size()&&sc[si].p<=pass){t->sr_t=sc[si].sr;t->coin_t=sc[si].coin;si++;}
      if(shots.count(pass)){state=1;shotpass=pass;}
    }
    if(t->io_we && (t->io_a==0177522||t->io_a==0177532)){ unsigned x=((t->io_a==0177532)<<16)|t->io_d; h=h*31u+x; n++; if(dump)fprintf(df,"%ld %c %u\n",pass,t->io_a==0177532?'X':'Y',t->io_d);}
    if(!FAST){
      if(t->hsync&&!ohs){hsp=cyc-hs_last;hs_last=cyc;} ohs=t->hsync;
      if(t->vsync&&!ovs){vsp=cyc-vs_last;vs_last=cyc;} ovs=t->vsync;
      if(t->ce_pix){
        if(!ovb&&t->vblank){ if(state==3){ char nm[300]; sprintf(nm,"%s.%06ld.pgm",v[4],shotpass); FILE*f=fopen(nm,"wb"); fprintf(f,"P5 %d %d 255\n",wx,(int)(img.size()/wx)); fwrite(img.data(),1,img.size(),f); fclose(f); state=0;} else if(state==1)state=2; else if(state==2){state=3;img.clear();} frames++; }
        if(!t->hblank&&!t->vblank){ if(ohb)wx=0; wx++; if(state==3)img.push_back(t->level);} ohb=t->hblank; ovb=t->vblank;
      }
    }
    if(t->halted&&!lasthalt){lasthalt=cyc;fprintf(stderr,"HALT pass %ld\n",pass);break;}
    if(cyc-t0>200000000){fprintf(stderr,"STUCK pass %ld\n",pass);break;}
  }
  if(M)sum("END"); fclose(o); if(df)fclose(df);
  { FILE*f=fopen((on+".ram").c_str(),"wb"); for(int i=0;i<4096;i++){unsigned short w=ram[i];fwrite(&w,2,1,f);} fclose(f);}
  if(rp)printf("%ld pauses, %.2f s in all\n",npause,pcyc/39583333.0); printf("%s passes %ld cycles %ld (%.2f s) frames %ld hper %ld vper %ld lit %ld wx %d\n",v[4],pass,cyc,cyc/39583333.0,frames,hsp,vsp,npts,wx);
}
