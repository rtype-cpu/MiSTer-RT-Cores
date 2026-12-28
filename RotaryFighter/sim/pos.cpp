// pos <img> <game>: every H Position, V Position and Shorter Picture: where the picture sits between the sync pulses
#include "Vpztop.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
int main(int c,char**v){auto*t=new Vpztop;int g=atoi(v[2]);long T=0;
 t->game=g;t->sw=g==2?0x83:0x19;t->reset=1;t->joy=0;t->pause=0;t->flip=1;t->red=0;t->overlay=1;t->dl_wr=0;t->ha=t->va=t->sh=0;auto tick=[&]{t->clk_sys=0;t->eval();t->clk_sys=1;t->eval();T++;};
 FILE*f=fopen(v[1],"rb");int x,a=0;while((x=fgetc(f))!=EOF){t->dl_wr=1;t->dl_addr=a++;t->dl_data=x;tick();}t->dl_wr=0;for(int i=0;i<1000;i++)tick();t->reset=0;
 bool ok=true;auto val=[](int k){return k>4?k-13:k;};int L=g==2?240:224;
 auto toV=[&]{while(t->vs)tick();while(!t->vs)tick();};
 auto one=[&](int ha,int va,int sh){t->ha=ha;t->va=va;t->sh=sh;toV();toV();
  // one picture from vsync to vsync
  long t0=T,hs0=0,ps=0,pe=0,lastpe=0,vsE=0;int oh=1,oa=0,lines=0,nl=0,ce=0;long bp0=1e9,bp1=0,fp0=1e9,fp1=0,pl0=1e9,pl1=0,hw0=1e9,hw1=0,lp0=1e9,lp1=0,hsE=0,first=0,last=0,over=0;bool ov=false;int dots=0,d0=1<<30,d1=0;
  while(true){tick();if(t->vs&&ov)break;if(!t->vs&&!ov){vsE=T;ov=true;}
   int q=t->hs;if(q&&!oh){nl++;if(hs0){lp0=std::min(lp0,T-hs0);lp1=std::max(lp1,T-hs0);}hs0=T;if(pe){fp0=std::min(fp0,T-pe);fp1=std::max(fp1,T-pe);pe=0;}}if(!q&&oh){hsE=T;if(hs0){hw0=std::min(hw0,T-hs0);hw1=std::max(hw1,T-hs0);}}oh=q;
   int act=!t->hbl&&!t->vbl;if(act&&(t->hs||t->vs))over++;if(act&&t->ce_pix)dots++;
   if(act&&!oa){ps=T;lines++;if(!first)first=T;bp0=std::min(bp0,T-hsE);bp1=std::max(bp1,T-hsE);dots=t->ce_pix;}
   if(!act&&oa){pe=T;last=T;pl0=std::min(pl0,T-ps);pl1=std::max(pl1,T-ps);d0=std::min(d0,dots);d1=std::max(d1,dots);}oa=act;}
  long w=sh==1?1920:sh==2?1792:2048;bool good=T-t0==670720&&nl==261&&lp0==2560&&lp1==2560&&hw0==128&&hw1==128&&vsE-t0==10240&&!over&&lines==L&&pl0==w&&pl1==w&&bp0==bp1&&fp0==fp1&&d0==256&&d1==256;ok&=good;
  printf("H %2d V %2d short %d: sync-picture %.3f us, picture %.3f us (%d dots), picture-sync %.3f us; %.2f lines from picture sync to picture, %d lines, %.2f to the sync%s\n",val(ha),val(va),sh,bp0/40.,pl0/40.,d0,fp0/40.,(first-vsE)/2560.,lines,(T-last)/2560.,good?"":"  WRONG");};
 for(int s=0;s<3;s++){for(int i=0;i<13;i++)one(i,0,s);for(int i=1;i<13;i++)one(0,i,s);one(4,4,s);one(5,5,s);one(4,5,s);one(5,4,s);}
 printf("game %d: %s\n",g,ok?"all right":"NOT ALL RIGHT");return 0;}
