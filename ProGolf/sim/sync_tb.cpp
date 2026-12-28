#include "Vcrtc6845.h"
#include "verilated.h"
#include <algorithm>
#include <cstdio>
#include <map>
#include <set>
// every setting: sync count, length, distance. Then random changes of the settings
int main(){auto*t=new Vcrtc6845;t->ce_dot=1;long n=0,bad=0;
 auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();n++;};
 for(int m=0;m<3;m++){int mb=0;std::set<long> fr;for(int h=0;h<16;h++)for(int v=0;v<16;v++){
  t->short_frame=m>0;t->narrow=m==2;t->h_adj=h;t->v_adj=v;
  int L=m==0?344:m==1?344:332,N=m==0?296:m==1?270:280;
  for(int i=0;i<2*344*300;i++)tick();
  int ph=t->hsync,pv=t->vsync;long hs=0,vs=0,hl=0,vl=0,la=0,act=0,over=0;
  for(long i=0;i<4L*L*N;i++){tick();if(t->hsync&&!ph)hs++;if(t->vsync&&!pv)vs++;hl+=t->hsync;vl+=t->vsync;act+=!t->hblank&&!t->vblank;over+=(!t->hblank&&t->hsync)||(!t->vblank&&t->vsync&&!t->hblank);ph=t->hsync;pv=t->vsync;}
  bool ok=hs==4*N&&vs==4&&hl==4L*N*24&&vl==4L*L*(m?3:16)&&act==4L*65536&&over==0;
  if(!ok){mb++;if(mb<5)printf("mode %d h %d v %d: hs %ld vs %ld hl %ld vl %ld act %ld over %ld\n",m,h,v,hs,vs,hl,vl,act,over);}}
  printf("mode %d: %d of 256 positions wrong\n",m,mb);}
 // changes at random moments
 srand(1);long minh=1e9,maxh=0,lh=0,maxv=0,minv=1e9,lv=0,wv=0,wl=1e9,wh=0;int ph=0,pv=0;long vs=0;long hstart=0;std::set<long> hw,vw;
 for(long i=0,next=0;i<120000000;i++){if(i==next){int m=rand()%3;t->short_frame=m>0;t->narrow=m==2;t->h_adj=rand()&15;t->v_adj=rand()&15;next=i+1000+rand()%400000;}
  tick();if(t->hsync&&!ph){if(lh){minh=std::min(minh,n-lh);maxh=std::max(maxh,n-lh);}lh=n;}if(!t->hsync&&ph)hw.insert(n-lh);
  if(t->vsync&&!pv){if(lv){minv=std::min(minv,n-lv);maxv=std::max(maxv,n-lv);}lv=n;vs++;}if(!t->vsync&&pv)vw.insert(n-lv);ph=t->hsync;pv=t->vsync;}
 printf("random changes: %ld pictures, line %ld..%ld dots, picture %ld..%ld dots; hsync lengths",vs,minh,maxh,minv,maxv);for(long x:hw)printf(" %ld",x);printf("; vsync lengths");for(long x:vw)printf(" %ld",x);puts("");}
