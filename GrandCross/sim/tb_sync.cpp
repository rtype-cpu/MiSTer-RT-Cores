// The picture position changes at random moments: every sync pulse must stay whole.
//   build_sync.sh ; obj_sync/tb_sync [changes] [seed]
#include "Vraster.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main(int c,char**v){
 int N=c>1?atoi(v[1]):2000,done=0;srand(c>2?atoi(v[2]):1);auto*t=new Vraster;
 long k=0,next=2000000,hr=-1,vr=-1,hp=-1,hs=0,vs=0,badh=0,badv=0,inp=0,pmin=1<<30,pmax=0,odd=0,lines=0,badl=0;int h=0,V=0;t->hpos=0;
 const long H=32*7,L=448*7,VW=16*L,F=268*L;
 for(;done<N||k<next+2*F;k++){
  if(k==next&&done<N){int n;do n=rand()&15;while(n==t->hpos);t->hpos=n;done++;if(t->hsync)inp++;
   // every third change comes inside or beside a sync pulse
   next=k+1+(rand()%3?rand()%(F/2):L-hr%L+rand()%(3*H));}
  t->clk=0;t->eval();t->clk=1;t->eval();
  if(t->hsync&&!h){if(hr>=0){long p=k-hr;if(p<pmin)pmin=p;if(p>pmax)pmax=p;if(p!=L)odd++;}hr=k;hs++;lines++;}
  if(!t->hsync&&h&&hr>=0&&k-hr!=H)badh++;
  if(t->vsync&&!V){if(vr>=0&&(k-vr!=F||lines!=268))badl++;vr=k;vs++;lines=0;}
  if(!t->vsync&&V&&vr>=0&&k-vr!=VW)badv++;
  h=t->hsync;V=t->vsync;}
 printf("changes %d, %ld of them during a sync pulse | line pulses %ld, wrong length %ld | picture pulses %ld, wrong length %ld, wrong distance or not 268 lines %ld | line distance %ld to %ld clocks (normal %ld), %ld not normal\n",done,inp,hs,badh,vs,badv,badl,pmin,pmax,L,odd);
 return badh||badv||badl;}
