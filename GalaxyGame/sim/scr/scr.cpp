// screen.sv alone: position changes at random moments, and every dot of the picture against a model
#include "Vscreen.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <random>
#include <vector>
int main(int c,char**a){ int what=atoi(a[1]); auto*t=new Vscreen; std::mt19937 r(7+what); auto k=[&]{t->clk=0;t->eval();t->clk=1;t->eval();};
 const long L=2496,F=L*264; t->reset=1; for(int i=0;i<20;i++)k(); t->reset=0;
 if(what==0){ int N=atoi(a[2]); r.seed(atoi(a[3])); for(int i=0;i<2*F;i++)k();
  bool ph=t->hsync,pv=t->vsync,h0=0,v0=0; long T=0,hb=0,vb=0,lh=-1,lv=-1,next=r()%F,hs=0,vs=0,bh=0,bv=0,gh=0,gv=0,in=0,mv=0,inh=0,inv=0,minfp=1e9; int done=0; long end=-1,lastpic=0;
  for(;end<0||T<end;T++){ if(done<N&&T==next){int m=done%4; if(m==1&&!t->hsync)next++; else if(m==2&&!t->vsync)next++; else{ inh+=t->hsync;inv+=t->vsync; int q=r()%3; if(q!=1)t->h_adj=r()&15; if(q!=0)t->v_adj=r()&15; if(r()%5==0)t->fill=r()&1; done++; next=T+1+r()%(F+F/2); if(done==N)end=T+4*F;}}
   k(); if(t->hsync&&!ph){hs++; if(lh>=0){long g=T-lh; if(labs(g-L)>180)gh++; else if(g!=L)mv++;} lh=hb=T;h0=1;} if(!t->hsync&&ph&&h0&&T-hb!=186)bh++;
   if(t->vsync&&!pv){vs++; if(lv>=0&&labs(T-lv-F)>15*L+180)gv++; lv=vb=T;v0=1;} if(!t->vsync&&pv&&v0&&labs(T-vb-3*L)>0)bv++;
   if((t->hsync&&!t->hblank)||(t->vsync&&!t->vblank))in++; ph=t->hsync;pv=t->vsync;}
  printf("%d changes (%ld inside a line pulse, %ld inside a picture pulse), %ld pictures: %ld line pulses, %ld of wrong length, %ld with a wrong distance, %ld moved once; %ld picture pulses, %ld of wrong length, %ld with a wrong distance; %ld clocks of sync in the picture\n",done,inh,inv,T/F,hs,bh,gh,mv,vs,bv,gv,in); return 0; }
 int mode=what-1; t->horizontal=mode&1; t->flip=mode>>1&1; t->fill=mode>>2&1; for(int i=0;i<2*F;i++)k();
 std::vector<int> ref(480*240,0); int NP=6000;
 for(int i=0;i<NP;i++){ int u=r()%3840,v=r()%3840,A=1+r()%15; if(i%10==0)u=(r()&1)?0:3839; if(i%10==1)v=(r()&1)?0:3839; t->u=u;t->v=v;t->amp=A;t->pt=1;k();t->pt=0;for(int j=0;j<60;j++)k();
  int l,d; switch(mode&3){case 0:l=3824-u;d=3840-v;break;case 1:l=3824-v;d=u;break;case 2:l=u;d=v;break;default:l=v;d=3840-u;}
  int l0=(int)floor(l/16.0),d0=(int)floor(d/8.0),fl=l-l0*16,fd=d-d0*8; for(int y=0;y<2;y++)for(int x=0;x<3;x++){int Y=l0+y,X=d0+x-1; if(Y<0||Y>239||X<0||X>479)continue; int add=((y?fl:16-fl)*(x==0?8-fd:x==1?8:fd)*A+64)>>7; int&q=ref[Y*480+X]; q=q+add>15?15:q+add;} }
 t->done=1;k();t->done=0; for(int i=0;i<2*F;i++)k();
 // the picture twice: read with ce_pix, and one clock before it
 std::vector<int> im[2]; int pl=0,phb=1,pvb=1; bool go=0; bool ov=t->vblank; long T=0; int w[2]={0,0},lines[2]={0,0},minw=999,maxw=0;
 while(1){ pl=t->level;phb=t->hblank;pvb=t->vblank; k(); T++; if(t->vblank&&!ov){ if(go)break; go=1;} ov=t->vblank; if(go&&t->ce_pix){ int L2[2]={t->level,pl},H[2]={t->hblank,phb},V[2]={t->vblank,pvb}; for(int s=0;s<2;s++){ if(!H[s]&&!V[s]){im[s].push_back(L2[s]);w[s]++;} else if(w[s]){minw=std::min(minw,w[s]);maxw=std::max(maxw,w[s]);w[s]=0;lines[s]++;} } } }
 if(w[1]){w[1]=0;lines[1]++;} int bad[2]={0,0}; auto g=[](int q){return (int)lround(255*pow(q/15.0,1/2.2));}; for(int s=0;s<2;s++){ if(im[s].size()!=480*240)bad[s]=-1; else for(int i=0;i<480*240;i++)if(im[s][i]!=g(ref[i]))bad[s]++; }
 int lit=0;for(int q:ref)lit+=q>0; printf("horizontal %d flip %d stretched %d: %d points, %d lit dots; width %d to %d, lines %d/%d; different dots: read with ce_pix %d, one clock before %d\n",mode&1,mode>>1&1,mode>>2&1,NP,lit,minw,maxw,lines[0],lines[1],bad[0],bad[1]); }
