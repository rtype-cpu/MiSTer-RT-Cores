// tb_input <img> sync <pictures> <seed>: about 1000 random changes of Line Rate, Flip Screen and P2 Picture at random moments:
//   every sync pulse whole, and picture, blanking and sync the same just before and just after the clock edge that takes a dot
// tb_input <img> coin <presses> <seed> [first game]: a bot plays; presses of 0.02 to 2 s at random moments; counts the credits given
// tb_input <img> pause <game frames> <0 or 1> <seed> <log>: a bot plays; at 100 random moments (last one: 620 pictures) a pause
//   (1) or none (0); at every third a coin press: 0.02 s during the pause, or (0) a short one at the same moment of the
//   program; (2): the coin button is pressed before the pause and let go in it, or pressed in it and let go 0.3 s after it
#include "Vmmagic.h"
#include "Vmmagic___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <map>
typedef unsigned char u8; typedef std::vector<u8> V;
static V rd(const char*n){V v;FILE*f=fopen(n,"rb");if(!f){printf("no %s\n",n);exit(1);}fseek(f,0,SEEK_END);v.resize(ftell(f));rewind(f);if(fread(v.data(),1,v.size(),f)!=v.size())exit(1);fclose(f);return v;}
#ifdef SIM_FAST
const long DOT=4;
#else
const long DOT=8;
#endif
const long PIC=384*264*DOT; const double SEC=PIC*60.606;
static double rnd(){return rand()/(RAND_MAX+1.0);}
int main(int c,char**v){
 V img=rd(v[1]);auto*t=new Vmmagic;auto*r=t->rootp;auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();};
 t->serve_n=3;t->start_n=3;t->coin_n=1;t->adc1=t->adc2=0x80;t->dsw=0xff;t->flip=t->p2_upright=t->slow_line=t->pause=0;t->reset=1;
 for(size_t i=0;i<img.size();i++){t->dl_wr=1;t->dl_addr=i;t->dl_data=img[i];tick();}t->dl_wr=0;while(!t->frame)tick();t->reset=0;
 const u8*ram=(const u8*)&r->mmagic__DOT__ram[0];
 if(!strcmp(v[2],"sync")){int n=atoi(v[3]);srand(atoi(v[4]));long next=0,chg=0,edges=0,bad=0;int pics=0;std::map<long,long>hw,vw,hp,vp;long T=0,h0=0,v0=0;int ph=0,pv=0;long lines=0,vl=0,vl0=0;
  while(pics<n){if(T>=next){int k=rand()%3;if(k==0)t->slow_line^=1;else if(k==1)t->flip^=1;else t->p2_upright^=1;chg++;next=T+1+(long)(rnd()*2*n*PIC/1000);}
   t->clk=0;t->eval();unsigned a=t->rgb|t->hblank<<24|t->vblank<<25|t->hsync<<26|t->vsync<<27;bool e=t->ce_pix;t->clk=1;t->eval();T++;unsigned b=t->rgb|t->hblank<<24|t->vblank<<25|t->hsync<<26|t->vsync<<27;
   if(e){edges++;if(a!=b)bad++;}
   if(t->hsync!=ph){if(t->hsync){if(h0)hp[T-h0]++;h0=T;lines++;}else if(h0)hw[T-h0]++;ph=t->hsync;}
   if(t->vsync!=pv){if(t->vsync){if(v0)vp[lines-vl0]++;v0=T;vl0=lines;}else if(v0)vw[lines-vl0]++;pv=t->vsync;}
   if(t->frame)pics++;}
  printf("%ld changes in %d pictures, %ld lines; dots read %ld, different just after the edge %ld\n",chg,pics,lines,edges,bad);
  auto pr=[&](const char*s,std::map<long,long>&m,double k){printf("%s:",s);for(auto&x:m)printf(" %gx%ld",x.first/k,x.second);puts("");};
  pr("H sync width in dots",hw,DOT);pr("line length in dots",hp,DOT);pr("V sync width in lines",vw,1);pr("lines a picture",vp,1);return 0;}
 // the bot: follows the ball, serves again and again, starts a game whenever there is a credit and no game
 bool pm=!strcmp(v[2],"pause");int g=0,pics=0;long cred=0,starts=0,wr=0;u8 oldc=0;unsigned h=2166136261u;bool play=false;long clk=0,vis=0;
 int frames=pm?atoi(v[3]):0;FILE*fl=pm?fopen(v[6],"w"):0;srand(atoi(v[pm?5:4]));
 int np=100,done=0;std::vector<long>at,wt,ln,cp;long left=0,wait=-1,len=0,coinoff=0,lost=0,longest=0,cin=0;
 if(pm){for(int i=0;i<np;i++){at.push_back(130+(long)i*(frames-150)/np+rand()%((frames-150)/np));wt.push_back(rnd()*PIC);ln.push_back(i==np-1?620*PIC:SEC*.03+rnd()*2*PIC);cp.push_back(i%3==0||i==np-1);}}
 int presses=pm?0:atoi(v[3]),did=0;long tc=pm?0:(long)(SEC*(1.2+rnd()));bool low=false;double shortest=9,longp=0;std::map<int,int>where;int want=0;
 long startat=-1;bool coin0=false;
 auto state=[&]{return play?1:cred?2:0;};
 while(1){
  if(pm){if(g>=frames)break;
   if(left>0){t->pause=1;left--;if(cp[done-1]&&atoi(v[4])==2){bool a=done%2;if(a&&left==len/2)t->coin_n=1;if(!a&&left==len/2)t->coin_n=0,cin++,coinoff=SEC*.3;}else if(cp[done-1]){long p=len-left;if(p==len/4)t->coin_n=0,cin++;if(p==len/4+(long)(SEC*.02))t->coin_n=1;}if(!left)t->pause=0;}
   else if(wait>=0&&wait--==0){if(atoi(v[4])){len=left=ln[done];lost+=len;if(len>longest)longest=len;}else if(cp[done]){t->coin_n=0;cin++;coinoff=2000;}done++;}
   if(atoi(v[4])==2&&!left&&wait>=0&&wait==wt[done]/3&&cp[done]&&done%2==0)t->coin_n=0,cin++;
   if(coinoff>0&&!left&&--coinoff==0)t->coin_n=1;
  }else{if(clk>=tc){if(!low){if(did>=presses){if(clk>tc+SEC*4)break;}else{double d=did%4==0?.02+rnd()*.05:.02+rnd()*1.98;if(d<shortest)shortest=d;if(d>longp)longp=d;where[state()]++;t->coin_n=0;low=true;did++;tc=clk+(long)(d*SEC);}}
     else{t->coin_n=1;low=false;if(did<presses)tc=clk+(long)(SEC*(.05+rnd()*1.5));else tc=clk;}}}
  tick();clk++;if(t->frame){pics++;
   if(!play){bool s=ram[10]>0&&(pm?g<62:pics%60>40);if(pm)s=ram[10]>0;t->start_n=s?2:3;}else t->start_n=3;}
  if(t->dbg_wr){wr++;unsigned x=t->dbg_a|t->dbg_io<<16|t->dbg_do<<20;for(int k=0;k<4;k++)h=(h^(x>>k*8&255))*16777619u;
   if(!t->dbg_io&&t->dbg_a==0x200a){u8 n=t->dbg_do;int a=(oldc>>4)*10+(oldc&15),b=(n>>4)*10+(n&15);if(b>a)cred+=b-a;oldc=n;}}
  if(t->dbg_rd&&t->dbg_m1){int a=t->dbg_a;
   if(a==0x0187){play=true;starts++;}                     // a credit was taken for a game
   if(a==0x00f4)play=false;                              // title
   if(a==0x0134&&play)play=false;
   if(a==0x01f7||a==0x01fc){if(fl)fprintf(fl,"%d %08x\n",g,h);g++;
    if(pm&&g==60)t->coin_n=0;if(pm&&g==63)t->coin_n=1;
    int x=ram[0x161]-0x12+((g/97)%7-3)*(pm?4:12);if(x<0)x=0;if(x>255)x=255;t->adc1=t->adc2=x;t->serve_n=g%90<12?0:3;
    if(pm&&done+(wait>=0)<np&&g>=at[done]&&!left)wait=wt[done];}
   if(pm&&a==0x0428&&g<63&&++vis==50)t->coin_n=1;}
 }
 if(pm){fclose(fl);printf("pauses %s: %d game frames in %d pictures, %d moments, paused %.1f pictures (longest %.2f s), %ld writes, coins pressed %ld + 1, credits given %ld, games %ld, credit now %02x lives %02x, score %02x%02x%02x, hash %08x\n",v[4],g,pics,done,lost/(double)PIC,longest/SEC,wr,cin,cred,starts,ram[10],ram[0x159],ram[5],ram[4],ram[3],h);}
 else printf("seed %s: %d presses of %.3f to %.2f s (title/credit screen %d, play %d, other %d) in %.0f s, credits given %ld, games %ld\n",v[4],did,shortest,longp,where[0]+where[2],where[1],0,clk/SEC,cred,starts);
}
