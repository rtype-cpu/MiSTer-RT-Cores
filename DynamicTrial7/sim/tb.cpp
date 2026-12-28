// tb <rom image> <out prefix> <frames> [key=value ...]
//  script=file   lines "frame name value"; names in1 in2 sys sys2 pause scr flip reset ha va snd
//  dump=N        memory of all processors every N frames; pics=N: pictures of the shown screen every N frames as RGB555
//  pseed=N       random pauses; paused pictures are not counted, so memory and sound writes must be those of a run without
//  rlat=seed     (build with CHK=1) accesses of the SDRAM start later at random
//  slow=1        loading through the memory controller; slow=3 only the first 16 KB of each 512 KB, with random gaps between the bytes
//  tap0/tap1 mask in a script: pad buttons for 0.02 s, from a random clock of the next picture on; longpause=frame,s: one pause, not counted; in it
//  ptap=mask presses pad buttons of player 1 for 0.02 s, twice
//  resets=N,seed  N resets at random clocks, each after 90 to 200 pictures; prints the last whole picture before each
//  shots=a,b     .ppm files; ylog=1 sound chip writes; wav=1 audio 48 kHz; rst=N reset ends N clocks later; nv=file, nvout=file; quiet=1
#include "Vsimtop.h"
#include "Vsimtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <set>
#include <string>
#include <vector>
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned long long u64;
#include <csignal>
#include <sys/time.h>
#include <ucontext.h>
static std::vector<void*> pcs; static void onprof(int,siginfo_t*,void*u){if(pcs.size()<pcs.capacity())pcs.push_back((void*)((ucontext_t*)u)->uc_mcontext.gregs[REG_RIP]);}
double sc_time_stamp(){return 0;}
int main(int argc,char**argv){
  std::map<std::string,std::string> K; for(int i=4;i<argc;i++){std::string s=argv[i];auto p=s.find('=');K[s.substr(0,p)]=p==std::string::npos?"1":s.substr(p+1);}
  auto num=[&](const char*k,int d){return K.count(k)?(int)strtol(K[k].c_str(),0,0):d;};
  if(K.count("seed")){static std::string a="+verilator+seed+"+K["seed"];const char*v[]={argv[0],a.c_str()};Verilated::commandArgs(2,v);} else {static const char*v[]={argv[0],"+verilator+seed+7"};Verilated::commandArgs(2,v);}
  std::string out=argv[2]; int NF=atoi(argv[3]); auto*t=new Vsimtop; auto*r=t->rootp;
  FILE*f=fopen(argv[1],"rb"); std::vector<u8> R(0x548000); if(!f||fread(R.data(),1,R.size(),f)!=R.size()){puts("rom?");return 1;} fclose(f);
  std::multimap<int,std::pair<std::string,int>> ev; if(K.count("script")){f=fopen(K["script"].c_str(),"r"); if(!f){puts("script?");return 1;} char k[32];int fr,v; while(fscanf(f,"%d %31s %i",&fr,k,&v)==3)ev.insert({fr,{k,v}}); fclose(f);}
  std::set<int> shots; {std::string s=K["shots"]; char*p=strtok(&s[0],","); while(p){shots.insert(atoi(p));p=strtok(0,",");}}
  auto tick=[&]{t->clk=1;t->eval();t->clk=0;t->eval();};
  int nres=0,rdone=0; long rc=0; u64 lastph=0,rr=1; int rf=0,nvch=0; if(K.count("resets")){unsigned q=1;sscanf(K["resets"].c_str(),"%d,%u",&nres,&q);rr=q*2654435761ull+7;NF=1<<30;}
  int tapm[2]={0,0}; long tapd[2]={0,0},tape[2]={0,0}; long lpf=-1,lpc=0,lpt=0; if(K.count("longpause")){double q=1;sscanf(K["longpause"].c_str(),"%ld,%lf",&lpf,&q);lpt=(long)(q*81e6);}
  auto apply=[&](const std::string&k,int v){ if(k=="in1")t->in1=v;else if(k=="in2")t->in2=v;else if(k=="sys")t->sys=v;else if(k=="sys2")t->sys2=v;else if(k=="pause")t->pause=v;else if(k=="scr")t->scr_sel=v;else if(k=="flip")t->flip=v;else if(k=="reset")t->reset=v;else if(k=="ha")t->h_adj=v;else if(k=="va")t->v_adj=v;else if(k=="snd")t->snd_sel=v;else if(k=="tap0"||k=="tap1"){tapm[k[3]-48]=v;tapd[k[3]-48]=rand()%1300000+1;}else if(k=="joy0")t->joy0=v;else if(k=="joy1")t->joy1=v;else printf("? %s\n",k.c_str()); };
  t->rlat=num("rlat",0); t->clk=0;t->init=1;t->reset=1;t->fastload=!num("slow",0); for(int i=0;i<8;i++)tick(); t->init=0;
  auto&M=r->simtop__DOT__m; while(!t->sd_ready)tick();
  if(t->fastload){for(int a=0;a<0x540000;a++){int bank,w;int b3=a>>20; auto put=[&](int bk,int wa){u16&x=M[bk<<21|wa]; if(a&1)x=(x&255)|R[a]<<8;else x=(x&0xff00)|R[a];}; 
      if(b3==0)put(a>>19&1?3:0,(a&0x7ffff)>>1); else if(b3==5)put(3,0x40000|(a&0x3ffff)>>1); else {int o=a-0x100000,wa=(o>>1&0xfffff)<<1|(o>>21&1);put(1,wa);put(2,wa);} }
    for(int a=0x540000;a<0x548000;a++){t->wr_req=1;t->wr_a=a;t->wr_d=R[a];tick();} t->wr_req=0; }
  else {bool part=num("slow",1)==3; long bad=0,cnt=0; u64 rq=88172645463325252ull; unsigned e0=t->errors;
    auto skip=[&](int a){return part&&a<0x540000&&(a&0x7ffff)>=0x4000;};
    for(int a=0;a<0x548000;a++){if(skip(a))continue;t->wr_req=1;t->wr_a=a;t->wr_d=R[a];tick();t->wr_req=0;tick();while(t->wr_busy)tick(); if(part){rq^=rq<<13;rq^=rq>>7;rq^=rq<<17;for(int i=rq>>40&63;i>0;i--)tick();}}
    for(int a=0;a<0x540000;a++){if(skip(a))continue;cnt++;int b3=a>>20,bk,wa; if(b3==0){bk=a>>19&1?3:0;wa=(a&0x7ffff)>>1;}else if(b3==5){bk=3;wa=0x40000|(a&0x3ffff)>>1;}else{int o=a-0x100000;wa=(o>>1&0xfffff)<<1|(o>>21&1);bk=1;if((M[2<<21|wa]>>(a&1?8:0)&255)!=R[a])bad++;} if((M[bk<<21|wa]>>(a&1?8:0)&255)!=R[a])bad++;} printf("loading through the controller: %ld bytes, %ld wrong, errors %u (before: %u)\n",cnt,bad,t->errors,e0); fflush(stdout);
    if(part)return 0; }
  if(K.count("nv")){f=fopen(K["nv"].c_str(),"rb");u8 b[512];if(!f||fread(b,1,512,f)!=512){puts("nv?");return 1;}fclose(f);for(int i=0;i<600;i++)tick();for(int i=0;i<512;i++){t->nv_wr=1;t->nv_a=i;t->nv_d=b[i];tick();}t->nv_wr=0;}
  {auto g=ev.equal_range(0);for(auto e=g.first;e!=g.second;++e)apply(e->second.first,e->second.second);}
  for(int i=0;i<num("rst",100);i++)tick(); t->reset=0;
  int dump=num("dump",0),pics=num("pics",0),from=num("from",0); FILE*fd=dump?fopen((out+".mem").c_str(),"wb"):0,*fp=pics?fopen((out+".pic").c_str(),"wb"):0,*fy=num("ylog",0)?fopen((out+".y").c_str(),"w"):0,*fw=num("wav",0)?fopen((out+".pcm").c_str(),"wb"):0,*fh=fopen((out+".hash").c_str(),"w");
  FILE*fi=num("ilog",0)?fopen((out+".in").c_str(),"w"):0;
  std::vector<u16> pic(320*240,0); size_t pi=0; int n=num("n0",0); u64 clk=0,odd=0; bool pcp=false; long audn=0; double ap=0; u64 ah=1469598103934665603ull; u64 lastclk=0;
  int pseed=num("pseed",0); long pcd=0,npause=0; u64 rs=pseed*2654435761u+1; auto rnd=[&]{rs^=rs<<13;rs^=rs>>7;rs^=rs<<17;return rs;}; if(pseed)pcd=5000000+rnd()%9000000;
  std::map<std::string,int> syncs; u64 vs0=0,hs0=0; int badsync=0; std::string adj="0 0";
  int blog=num("blog",0); int phs=0,pvs=0,hlen=0,hw=0,vl=0; u64 ls=0; std::map<int,int> hlens; int vsl=0;
  auto&r0h=r->simtop__DOT__board__DOT__ram__DOT__hi__DOT__mem;auto&r0l=r->simtop__DOT__board__DOT__ram__DOT__lo__DOT__mem;auto&s0h=r->simtop__DOT__board__DOT__shr__DOT__hi__DOT__mem;auto&s0l=r->simtop__DOT__board__DOT__shr__DOT__lo__DOT__mem;auto&sn=r->simtop__DOT__board__DOT__snd__DOT__mem;
  if(num("prof",0)){pcs.reserve(200000);struct sigaction a={};a.sa_sigaction=onprof;a.sa_flags=SA_SIGINFO|SA_RESTART;sigaction(SIGPROF,&a,0);itimerval v={{0,1000},{0,1000}};setitimer(ITIMER_PROF,&v,0);}
  u64 edges=0,badedge=0; unsigned pv=0; int pce=0,ed=0;
  while(n<NF){
    tick(); clk++; {unsigned v=t->r|t->g<<8|t->b<<16|t->hblank<<24|t->vblank<<25|t->hsync<<26|t->vsync<<27; if(ed){ed=0;if(v!=pv)badedge++;} if(t->ce_pix&&!pce){edges++;ed=1;if(v!=pv)badedge++;} pv=v;pce=t->ce_pix;}
    nvch|=t->nv_changed;
    if(nres){auto rn=[&]{rr^=rr<<13;rr^=rr>>7;rr^=rr<<17;return rr>>11;}; if(!rc)rc=(90+rn()%110)*1358208L+rn()%1358208; if(--rc==0){
      if(!t->reset){printf("start %d ran %d pictures, last picture %016llx, memory errors %u, late %d\n",rdone,rf,lastph,t->errors,t->dbg_late);fflush(stdout);if(rdone==nres)break;t->reset=1;rc=10+rn()%3000000;}
      else {t->reset=0;rf=0;rdone++;}}}
    for(int i=0;i<2;i++){auto&j=i?t->joy1:t->joy0; if(tapd[i]&&!--tapd[i]){j|=tapm[i];tape[i]=1620000;} if(tape[i]&&!--tape[i])j&=~tapm[i];}
    if(lpf>=0&&n==lpf&&!lpc&&pi>1000){t->pause=1;lpc=1;npause++;printf("pause of %ld clocks\n",lpt);} else if(lpc&&lpt){lpt--;lpc++; if(lpt==40000000||lpt==60000000) // two presses in the pause
      if(num("ptap",0)){tapm[0]=num("ptap",0);tapd[0]=1;} if(!lpt)t->pause=0;}
    if(pseed&&--pcd<=0){t->pause=!t->pause;if(t->pause)npause++;pcd=t->pause?rnd()%(rnd()%4?3000000:60000000)+1:1000000+rnd()%80000000;}
    if(t->dbg_odd&&odd++<20)printf("V25: something that is not built, frame %d pc %05x\n",n,t->dbg_v25_pc);
    if(blog>0)for(int c=0;c<2;c++)if(t->dbg_as>>c&1){blog--;printf("%d %d.%d cpu%d %c %06x %04x be%d\n",n,t->dbg_count,t->dbg_h,c,t->dbg_rw>>c&1?'R':'W',c?t->dbg_a1:t->dbg_a0,c?t->dbg_d1:t->dbg_d0,c?t->dbg_be1:t->dbg_be0);}
    if(fy&&t->dbg_ywr)fprintf(fy,"%d %d %02x\n",n,t->dbg_ya,t->dbg_yd);
    if(t->ce_pix){ if(!t->hblank&&!t->vblank){if(pi<pic.size())pic[pi]=(t->r>>3)<<10|(t->g>>3)<<5|t->b>>3;pi++;}
      if(t->hsync&&!phs){hlens[(int)(clk-ls)]++;ls=clk;} if(!t->hsync&&phs)hw=clk-ls; phs=t->hsync;
      if((t->hsync&&!t->hblank)||(t->vsync&&!t->vblank))badsync++;
      if(t->vsync&&!pvs){if(vs0){char b[99];sprintf(b,"h pulse %d v pulse %d v period %d",hw,vl,(int)(clk-vs0));syncs[b]++;}vs0=clk;} if(!t->vsync&&pvs)vl=clk-vs0; pvs=t->vsync; }
    if(fw){ap+=48000.0/81e6;if(ap>=1){ap-=1;short s[2]={(short)t->audio_l,(short)t->audio_r};fwrite(s,2,2,fw);}}
    if(t->dbg_count==255&&t->dbg_h==0&&t->dbg_sub==0){            // end of the picture, as in MAME
      if((pseed||lpf>=0)&&!t->dbg_run){pi=0;continue;} n++; if(num("fr",0)){printf("end of picture %d\n",n);} if(n==0){pi=0;continue;} u64 ph=14695981039346656037ull; for(u16 v:pic)ph=(ph^v)*1099511628211ull; lastph=ph;rf++;
      u64 mh=14695981039346656037ull; if(t->dbg_run){for(int i=0;i<32768;i++)mh=(mh^(r0h[i]<<8|r0l[i]))*1099511628211ull;for(int i=0;i<32768;i++)mh=(mh^(s0h[i]<<8|s0l[i]))*1099511628211ull;for(int i=0;i<32768;i++)mh=(mh^sn[i])*1099511628211ull;}
      fprintf(fh,"%d %016llx %016llx %zu %d\n",n,ph,mh,pi,(int)t->dbg_run); 
      if(fp&&n%pics==0&&n>=from)fwrite(pic.data(),2,pic.size(),fp);
      if(fd&&n%dump==0&&n>=from){static u8 b[0x28000];for(int i=0;i<32768;i++){b[2*i]=r0h[i];b[2*i+1]=r0l[i];b[0x10000+2*i]=s0h[i];b[0x10001+2*i]=s0l[i];b[0x20000+i]=sn[i];}fwrite(b,1,sizeof b,fd);}
      if(shots.count(n)){char b[300];sprintf(b,"%s_%05d.ppm",out.c_str(),n);FILE*q=fopen(b,"wb");fprintf(q,"P6 320 240 255\n");for(u16 v:pic){u8 c[3]={(u8)((v>>10)*255/31),(u8)((v>>5&31)*255/31),(u8)((v&31)*255/31)};fwrite(c,1,3,q);}fclose(q);}
      pi=0; auto g=ev.equal_range(n);for(auto e=g.first;e!=g.second;++e)apply(e->second.first,e->second.second);
      if(n%200==0){fflush(fh);if(fp)fflush(fp);if(fd)fflush(fd);}
    }
  }
  if(num("prof",0)){itimerval v={};setitimer(ITIMER_PROF,&v,0);FILE*q=fopen((out+".prof").c_str(),"w");for(void*p:pcs)fprintf(q,"%p\n",p);fclose(q);}
  if(K.count("nvout")){t->reset=0;f=fopen(K["nvout"].c_str(),"wb");for(int i=0;i<512;i++){t->nv_a=i;for(int j=0;j<6;j++)tick();fputc(t->nv_q,f);}fclose(f);printf("settings memory read as the menu does it; changed by the game: %d\n",nvch);} // as ioctl_upload
  printf("done %d frames, memory chip errors %u, late lines %d, not built %llu, waits %u of %u, %u of %u, line lengths",n,t->errors,t->dbg_late,odd,t->waits0,t->acc0,t->waits1,t->acc1);for(auto&e:hlens)printf(" %d:%d",e.first,e.second);puts("");for(auto&e:syncs)printf("  sync: %s, %d times\n",e.first.c_str(),e.second);printf("  dots: %llu, picture or sync changing at the clock before or after: %llu\n",edges,badedge); printf("  dots with sync outside the blanking: %d, pauses %ld\n",badsync,npause);
  t->final();
  for(FILE*q:{fd,fp,fy,fw,fh,fi})if(q)fclose(q); return 0; }
