// pos_tb: the sync generator alone. All 512 H/V positions in every picture mode, standing still, then changed at random moments (also rate, speed, version, flip).
// Every sync pulse must be 224 clocks / 3 lines long and wholly inside the blank; line and picture lengths are listed.
#include "Vfi_video.h"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
#include <map>
static Vfi_video t; static long n=0,hs=-1,vs=-1,lines=0,vl=0,bad=0,badw=0,badv=0,np=0,nv=0; static bool oh,ov,ohb,ovb; static std::map<long,long> hp,vp; static long act=0,badact=0;
static int want=0;
static void clk(){ t.clk=0;t.eval();t.clk=1;t.eval();n++;
 if((t.hsync&&!t.hblank)||(t.vsync&&!t.vblank))bad++;
 if(t.hsync&&!oh){if(hs>=0)hp[n-hs]++;hs=n;lines++;np++;} if(!t.hsync&&oh&&n-hs!=224)badw++;
 if(t.vsync&&!ov){if(vs>=0)vp[n-vs]++;vs=n;vl=lines;nv++;} if(!t.vsync&&ov&&lines-vl!=3)badv++;
 if(!t.hblank&&ohb&&!t.vblank)act++; if(t.vblank&&!ovb){if((act<257||act>266||(want&&act!=want))&&nv>1)badact++;act=0;}
 oh=t.hsync;ov=t.vsync;ohb=t.hblank;ovb=t.vblank; }
static void rep(const char*s){ printf("%s: %ld lines, %ld pictures; sync outside blank %ld, wrong line sync %ld, wrong picture sync %ld, wrong height %ld\n  line %.3f to %.3f kHz (%zu lengths), picture %.3f to %.3f Hz\n",s,np,nv,bad,badw,badv,badact,48e3/hp.rbegin()->first,48e3/hp.begin()->first,hp.size(),48e6/vp.rbegin()->first,48e6/vp.begin()->first);
 hp.clear();vp.clear();hs=vs=-1;np=nv=bad=badw=badv=badact=0; }
int main(int c,char**v){ int part=atoi(v[1]); srand(part*100+atoi(v[2])+1); ohb=ovb=1;
 for(int i=0;i<2000000;i++)clk(); hp.clear();vp.clear();hs=vs=-1;np=nv=bad=badw=badv=badact=0;
 int q=atoi(v[2]),nq=atoi(v[3]); if(part<4){ t.rate50=part==1||part==2; t.v8275=part==2; t.narrow=part==3; for(int p=512*q/nq;p<512*(q+1)/nq;p++){t.hpos=p&15;t.vpos=p>>4; want=0; for(int i=0;i<(p%16?1800000:34000000);i++){if(i==(p%16?0:32000000)&&(p%16||1)){int v=p>>4,f=(part==0?6:part==1?20:part==2?18:14)+(v<=8?v:v-32);want=f>=0?266:f<-9?257:266+f;} clk();}} rep("positions"); }
 else { t.narrow=q; want=0; int all=part==5; for(int k=0;k<600;k++){ t.hpos=rand()&15;t.vpos=rand()%32; if(all){t.narrow=rand()&1;t.rate50=rand()&1;t.smooth=rand()&1;t.v8275=rand()&1;t.flip=rand()&1;} for(long i=rand()%400000;i>=0;i--)clk(); } rep(all?"positions, rate, speed, version, flip changed 600 times":"positions changed 600 times"); } }
