// pause.cpp : two machines side by side. "pause <pauses> <seed>": B is paused at random moments, A never; A stands still
// while B does, and every clock of game time all outputs and the CPU bus must agree, and all memory at every picture.
// "pos <changes> <seed>": B gets every CRT position, then changes at random moments; every sync pulse must be whole.
#include "Vpause_top.h"
#include "Vpause_top___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <vector>
typedef Vpause_top M; typedef unsigned char u8;
double sc_time_stamp(){return 0;}
#ifdef FAST
const int K=1;
#else
const int K=2;
#endif
const long FR=295920L*K;
static void tick(M*t){t->clk=1;t->eval();t->clk=0;t->eval();}
static void init(M*t,const char*rom){std::vector<u8>R(0x10000);FILE*f=fopen(rom,"rb");if(!f||fread(R.data(),1,0x10000,f)!=0x10000){puts("rom?");exit(1);}fclose(f);
  t->dip=0xf6;t->reset=1;for(int a=0;a<0x7800;a++){t->rom_we=1;t->rom_addr=a;t->rom_data=R[a<0x4000?a:a+0x8000];tick(t);}t->rom_we=0;for(int i=0;i<200;i++)tick(t);t->reset=0;}
#define C(m,x) m->rootp->pause_top__DOT__core__DOT__##x
template<class T>static bool same(const T&a,const T&b){return !memcmp(&a[0],&b[0],sizeof(a));}
static bool mem(M*a,M*b){return same(C(a,ram__DOT__mem),C(b,ram__DOT__mem))&&same(C(a,vs0__DOT__mem),C(b,vs0__DOT__mem))&&same(C(a,vs1__DOT__mem),C(b,vs1__DOT__mem))
  &&same(C(a,vf0__DOT__mem),C(b,vf0__DOT__mem))&&same(C(a,vf1__DOT__mem),C(b,vf1__DOT__mem))&&same(C(a,pal),C(b,pal));}
int main(int c,char**v){ const char*rom=v[1]; bool ps=!strcmp(v[2],"pause"); int N=atoi(v[3]); std::mt19937 g(atoi(v[4])); auto rnd=[&](long n){return (long)(g()%(unsigned long)n);};
  setvbuf(stdout,0,_IOLBF,0); M*a=new M,*b=new M; init(a,rom); init(b,rom);
  if(ps){
    long resumed=-9,gt=0,wall=0,bad=0,haltclk=0,memn=0; int pauses=0,midcoin=0,cdown=0,coins=0,junk=0,inside=0; bool ph=false; long hstart=0; std::map<long,int> len; std::map<int,int> at,off;
    long nextp=FR*200,rel=0; int st=0; unsigned joy=0; unsigned mouse=0; long coinat=FR*150,coinoff=0,mv=FR*300; int credits0=0; bool want=false; int cmax=0;
    long end=FR*100000; 
    while(gt<end){
      bool h=b->halt;
      if(!h){ // game-time inputs, the same for both
        if(coinat&&gt==coinat){joy|=128;coins++;cdown=1;coinoff=gt+FR+rnd(FR*6);coinat=0; }
        if(cdown&&gt==coinoff){joy&=~128u;cdown=0;coinat=gt+FR*2+rnd(FR*22);}
        if(gt>=FR*260&&gt%(FR*60)==0)joy|=32; if(gt%(FR*60)==FR*6)joy&=~32u;
        if(gt>=mv){mv=gt+FR/2+rnd(FR*8);joy=(joy&~31u)|rnd(32);a->ana0=b->ana0=rnd(65536); if(rnd(2)){int x=rnd(41)-20,y=rnd(41)-20;mouse=((~mouse)&(1<<24))|((y&255)<<16)|((x&255)<<8)|((y<0)<<5)|((x<0)<<4);}}
        a->joy0=b->joy0=joy; a->mouse=b->mouse=mouse;
      } else if(want&&junk&&wall%(FR/7)==0){ b->joy0=rnd(1024)|(junk>1?128:0); b->mouse=mouse^(1<<24)^0x050700; tick(b);wall++; b->mouse=mouse; } // B only: everything pressed during the pause
      if(!st&&pauses<N&&gt>=nextp){st=1;want=true;b->pause=1;rel=wall+FR+rnd(FR*5);junk=rnd(3); }
      if(st==1&&wall>=rel){st=2;want=false;b->pause=0;b->joy0=joy;b->mouse=mouse;}
      h=b->halt; if(h)b->clk=0;
      tick(b);wall++; if(h)haltclk++; else {tick(a);gt++;}
      if(b->halt&&!ph){pauses++;hstart=wall;at[b->line*1000+b->hcc]++; if(cdown)midcoin++; }
      if(!b->halt&&ph){resumed=gt; /* the sound adder's two registers settle during a pause in B, right after it in A */ len[wall-hstart]++;off[b->line*1000+b->hcc]++; st=0; if(pauses>=N)end=gt+FR*60; 
        // half of the pauses fall within a picture and a half of a coin going down or up
        long e=cdown?coinoff:coinat; nextp=(rnd(2)&&e>gt+FR*2)?e-FR*3/2+rnd(FR*3):gt+FR+rnd(FR*12); }
      ph=b->halt;
      if(!h){ bool d=a->rgb!=b->rgb||a->hb!=b->hb||a->vb!=b->vb||a->hs!=b->hs||a->vs!=b->vs||a->line!=b->line||a->hcc!=b->hcc||(gt>resumed+2&&a->audio!=b->audio)||a->sol!=b->sol||a->A!=b->A||a->D!=b->D||a->bus!=b->bus||a->sw!=b->sw;
        if(d&&!bad++)printf("FIRST DIFFERENCE at game frame %ld, after %d pauses: line %d %d A %04x %04x bus %02x %02x audio %d %d\n",gt/FR,pauses,a->line,b->line,a->A,b->A,a->bus,b->bus,a->audio,b->audio);
        if(gt%FR==0){memn++; if(!mem(a,b)&&!bad++)printf("MEMORY differs at game frame %ld\n",gt/FR);} int cr=C(a,ram__DOT__mem)[1]; if(cr>cmax)cmax=cr; }
      if(bad>1000)break;
    }
    printf("pauses %d (%d with the coin held), game frames %ld, paused frames %.3f, coins %d, highest credit %x, clocks that differ %ld, memory compared %ld times\n",pauses,midcoin,gt/FR,haltclk/(double)FR,coins,cmax,bad,memn);
    for(auto&x:at)printf("pause starts at line %d character %d: %d\n",x.first/1000,x.first%1000,x.second); for(auto&x:off)printf("pause ends at line %d character %d: %d\n",x.first/1000,x.first%1000,x.second);
    for(auto&x:len)printf("length %.4f pictures: %d\n",x.first/(double)FR,x.second);
  } else {
    long w=0,hw=0,vw=0,per=0,bad=0,badh=0,badv=0,pic=0,nh=0,nv=0,fbad=0,posbad=0; bool ph=false,pv=false; int fr=0,ch=0; long hsw[2]={0,0}; bool pf=false,pfv=false; long fw=0,fvw=0; std::map<long,long> hh,vh; std::map<int,int> seen; int cur=0; long nextc=0; bool pvb=true; std::map<int,int> chl;
    int settle=0; int hsx=-1;
    while(true){
      bool cp=b->ce_pix; 
      if(cp){ // values before this clock are one pixel
        if(b->hs){hw++;} if(b->hs&&!ph){ if(fr>=3&&fr<3+768&&settle>1){int want=290-2*(((cur&15)^8)-8); int x=C(b,hx)-1; if(x!=want)posbad++;} }
        if(!b->hs&&ph){ if(fr>2){hh[hw]++;nh++; if(hw!=26)badh++;} hw=0; }
        if(b->vs)vw++; if(b->vs&&!pv&&fr>=3&&fr<3+768&&settle>1){int want=248-(((cur>>4)^8)-8); if((int)C(b,vy)!=want)posbad++; else seen[cur]++;}
        if(!b->vs&&pv){ if(fr>2){vh[vw]++;nv++; if(vw!=1440)badv++;} vw=0;}
        ph=b->hs;pv=b->vs;
        if(b->fhs)fw++; if(!b->fhs&&pf){if(fr>2&&fw!=26)fbad++;fw=0;} if(b->fvs)fvw++; if(!b->fvs&&pfv){if(fr>2&&fvw!=1440)fbad++;fvw=0;} pf=b->fhs;pfv=b->fvs;
        if(a->rgb!=b->rgb||a->hb!=b->hb||a->vb!=b->vb)pic++;
        if(b->vb&&!pvb){fr++;settle++; if(fr>=3&&fr<3+768&&(fr-3)%3==0){cur=(fr-3)/3;b->hpos=cur&15;b->vpos=cur>>4;settle=0;} if(fr==3+768)nextc=w+1;} pvb=b->vb;
      }
      if(nextc&&w>=nextc){ if(ch>=N)break; b->hpos=rnd(16);b->vpos=rnd(16);ch++;chl[b->line/32]++;nextc=w+1+rnd(FR*2/3); if(ch==N)nextc=w+FR*3; }
      tick(a);tick(b);w++;
    }
    printf("positions with sync where it belongs %zu of 256, wrong %ld; random changes %d; line pulses %ld, not 26 pixels %ld; picture pulses %ld, not 4 lines %ld; after Flip Screen wrong %ld; picture or blanking differs from the unmoved machine in %ld pixels; frames %d\n",seen.size(),posbad,ch,nh,badh,nv,badv,fbad,pic,fr);
    for(auto&x:hh)printf("line pulse %ld pixels: %ld\n",x.first,x.second); for(auto&x:vh)printf("picture pulse %ld pixels: %ld\n",x.first,x.second);
  }
}
