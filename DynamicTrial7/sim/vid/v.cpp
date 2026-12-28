#include "Vvtb.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <set>
double sc_time_stamp(){return 0;}
int main(){auto*t=new Vvtb; std::map<long,long> hp,vp,hl,vl,hn; std::set<long> where,ph,pv; long c=0,hs0=-1,vs0=-1,chg=0,taken=0,bad=0,nh=0; int ph_=0,pv_=0,o=-1; unsigned long long x=88172645463325252ull; auto R=[&]{x^=x<<13;x^=x>>7;x^=x<<17;return x>>20;};
 int V[]={0,1,2,3,4,5,6,7,12,13,14,15}; long next=5000000; int frames=0; long end=0;
 while(!end||c<end){
  t->clk=1;t->eval();t->clk=0;t->eval();c++;
  if(chg<1000&&c>=next){t->h_adj=R()&15;t->v_adj=V[R()%12];if(R()&1)t->scr_sel=R()&1;if(R()&1)t->flip_sel=R()&1;chg++;next=c+1+R()%2700000;} if(chg==1000&&!end)end=c+4000000;
  int k=t->ha<<5|t->va; if(o>=0&&k!=o){taken++;where.insert(t->count*10000L+t->h*10L);ph.insert(t->ha);pv.insert(t->va);if(t->hsync||t->vsync)bad++;} o=k;
  if(t->hsync&&!ph_){if(hs0>=0)hl[c-hs0]++;hs0=c;nh++;} if(!t->hsync&&ph_)hp[c-hs0]++; ph_=t->hsync;
  if(t->vsync&&!pv_){if(vs0>=0){vl[c-vs0]++;hn[nh]++;}vs0=c;nh=0;frames++;} if(!t->vsync&&pv_)vp[c-vs0]++; pv_=t->vsync;
  if((t->hsync&&!t->hblank)||(t->vsync&&!t->vblank))bad++;
 }
 printf("%ld changes, %ld taken over in %d pictures, %zu H and %zu V values, bad %ld\n",chg,taken,frames,ph.size(),pv.size(),bad);
 for(long w:where)printf(" taken over at line %ld dot %ld\n",w/10000,w%10000/10);
 auto P=[](const char*n,std::map<long,long>&m){printf("%s:",n);for(auto&e:m)printf(" %ld (%ldx)",e.first,e.second);puts("");};
 P("line pulse, clocks",hp);P("picture pulse",vp);P("lines from pulse to pulse",hl);P("pictures from pulse to pulse",vl);P("line pulses in a picture",hn);}
