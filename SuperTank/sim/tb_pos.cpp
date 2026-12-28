// tb_pos vmode [changes] : the sync signals at every H and V Position value, and while the values change
#include "Vsupertank.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <set>
#include <map>
#include <string>
int main(int c,char**v){
  int m=atoi(v[1]);int NC=c>2?atoi(v[2]):200;auto*t=new Vsupertank;t->reset=1;t->vmode=m;t->joys=t->inputs=255;t->dsw=3;t->clk=0;t->eval();
  auto pix=[&]{do{t->clk=1;t->eval();t->clk=0;t->eval();}while(!t->ce_pix);};
  int bad=0,n=0;std::map<int,std::set<int>> hp,vp;std::set<int> lines,linelen,hw,vw;
  struct R{int lines=0,vw=0,nv=0,hon=0,act=0,hpos=0,vpos=0;bool ok=true;};
  auto pic=[&]{ // one picture, from the end of vertical blanking
    R r;static int hrun=0,ph=0,pv=0,since=0;while(t->vblank)pix();
    int y=0,phb=t->hblank;bool vb=false;static long last=0;static long now=0;
    while(1){ if(t->hsync){hrun++;} else if(hrun){hw.insert(hrun);if(hrun!=24)r.ok=false;hrun=0;}
      if(t->hsync&&!ph){linelen.insert(now-last);if(now-last!=330)r.ok=false;last=now;r.lines++;r.hpos=since;}
      if(t->vsync&&!pv){r.nv++;r.vpos=y;} if(t->vsync)r.vw++;
      if((t->hsync||t->vsync)&&!t->hblank&&!t->vblank)r.act++;
      if(!t->hblank&&phb){y++;} if(t->hblank&&!phb)since=0; else since++;
      phb=t->hblank;ph=t->hsync;pv=t->vsync;now++;pix();
      if(t->vblank)vb=true; if(vb&&!t->vblank)break; }
    return r;};
  int L=m==1?315:m==2?262:286;
  t->hpos=0;t->vpos=0;pic();pic();
  for(int h=0;h<16;h++)for(int w=0;w<16;w++){t->hpos=h;t->vpos=w;pic();pic();hw.clear();linelen.clear();R r=pic();n++;
    vw.insert(r.vw);lines.insert(r.lines);hp[h].insert(r.hpos);vp[w].insert(r.vpos);
    if(!r.ok||r.lines!=L||r.vw!=990||r.nv!=1||r.act){bad++;if(bad<5)printf("bad h%d v%d lines %d vwidth %d vcount %d active %d\n",h,w,r.lines,r.vw,r.nv,r.act);}}
  printf("vmode %d: %d settings, %d with broken sync; lines",m,n,bad);for(int x:lines)printf(" %d",x);
  printf("\n H start after the picture:");for(auto&k:hp)for(int x:k.second)printf(" %d",x);
  printf("\n V start line:");for(auto&k:vp)for(int x:k.second)printf(" %d",x);
  // change the values at random moments
  srand(5);int glitch=0,ch=0;hw.clear();linelen.clear();
  for(int i=0;i<200;i++){int d=rand()%(330*L);for(int j=0;j<d;j++)pix();t->hpos=rand()&15;t->vpos=rand()&15;
    R r=pic();r=pic();ch++;}
  // measured directly instead: widths and spacing of every pulse while the values change
  long now=0,lv=-1;int hr=0,vr=0,pv=0,wh=0,wv=0,nov=0,ph=0;long lh=-1;int odd=0;
  for(int i=0;i<NC;i++){int d=330*L+rand()%(330*L);for(int j=0;j<d;j++){pix();now++;
      if(t->hsync)hr++;else if(hr){if(hr!=24)wh++;hr=0;}
      if(t->hsync&&!ph){if(lh>=0&&(now-lh>380||now-lh<280))odd++;lh=now;}
      if(t->vsync)vr++;else if(vr){if(vr<960||vr>1020)wv++;vr=0;}
      if(t->vsync&&!pv){if(lv>=0&&(now-lv<330L*(L-20)||now-lv>330L*(L+20)))nov++;lv=now;}pv=t->vsync;ph=t->hsync;}
    t->hpos=rand()&15;t->vpos=rand()&15;}
  printf("\n %d changes at random moments: cut H pulses %d, lines of odd length %d, cut V pulses %d, missing or extra V pulses %d\n",NC,wh,odd,wv,nov);
}
