// The game stores its scores while the SD card side reads or writes them, at every offset.
// The SD card side works like hps_io: hold, then an address for each byte, the byte is taken "gap" clocks later.
#include "Vnvtest.h"
#include <cstdio>
#include <cstdlib>
static Vnvtest*t; static long n; static int changes; static bool req;
static void clk(){ t->clk=1;t->eval();t->clk=0;t->eval();n++; if(t->change)changes++; if(t->req)req=true; }
static unsigned char st[256],ram[256]; static bool fresh[256];
int main(){ t=new Vnvtest; t->clk=0; t->eval(); srand(1);
 long tests=0,bad=0,mixed=0,again=0,hang=0,oldf=0,newf=0;
 for(int mode=0;mode<2;mode++) for(int gap: {3,5,8,13,24,48,97}) for(int off=-320; off<256*gap+400; off+=(gap<13?1:1+rand()%(gap/6))) {
  // a new start: what is stored is known, some words are written by the game
  t->hps_hold=1; for(int i=0;i<256;i++){ st[i]=rand()&15; t->hps_addr=i; t->hps_din=st[i]; t->hps_wr=1; clk(); } t->hps_wr=0; t->hps_hold=0; for(int i=0;i<900&&(i<4||t->busy);i++)clk();
  t->recall=1; clk(); clk(); t->recall=0; for(int i=0;i<9;i++)clk(); t->menu=1; for(int i=0;i<4;i++)clk();
  for(int i=0;i<256;i++) fresh[i]=false;
  int cnt=(tests%3==0)?256:rand()%256+1; for(int k=0;k<cnt;k++){ int i=cnt==256?k:rand()&255; ram[i]=rand()&15; fresh[i]=true; t->addr=i; t->din=ram[i]; t->we=1; clk(); } t->we=0;
  unsigned char fin[256],file[256],load[256]; for(int i=0;i<256;i++){ fin[i]=fresh[i]?ram[i]:st[i]; load[i]=rand()&15; }
  changes=0; req=false; bool sync=(tests%5)==0; // recall right after the store
  long T0=n+330, H=T0, end=T0+20+256*gap; int i=0; bool done=false; long s=T0+off;
  while(n<end+30||n<s+30){ t->store = n>=s&&n<s+20; if(n==H) done=changes>0; if(sync) t->recall = n>=s+3&&n<s+6;
   t->hps_hold = n>=H&&n<end; t->hps_wr=0;
   if(n>=H+4&&i<256){ long k=n-(H+4); if(k%gap==0) t->hps_addr=k/gap; 
     if(mode){ if(k%gap==1&&k/gap<256){ t->hps_din=load[k/gap]; t->hps_wr=1; i=k/gap+1; } }
     else if(k%gap==gap-1){ i=k/gap; file[i]=t->hps_dout; i++; } }
   t->addr=rand()&255; clk(); }
  t->store=0; t->recall=0; t->hps_wr=0; long g=0; bool before=done; while(t->busy&&g<2000){clk();g++;} if(g>=2000){hang++;bad++;} for(int k=0;k<5;k++)clk();
  unsigned char game[256]; // a store that was complete before a file was loaded is replaced by the file
  for(int k=0;k<256;k++){ if(mode&&(!fresh[k]||before)) fin[k]=load[k]; game[k]=fresh[k]&&!sync?ram[k]:fin[k]; }
  // the game reads
  int e1=0,e2=0,e3=0,o=0,nw=0,df=0; for(int k=0;k<256;k++){ t->addr=k; clk(); clk(); if(t->dout!=game[k])e1++; }
  for(int k=0;k<256;k++){ t->hps_addr=k; clk(); clk(); if((t->hps_dout&15)!=fin[k]||(t->hps_dout>>4)!=15)e2++; }
  if(!mode){ for(int k=0;k<256;k++){ int f=file[k]&15; if((file[k]>>4)!=15||(f!=st[k]&&f!=fin[k]))e3++; if(st[k]!=fin[k]){df++; o+=f==st[k]; nw+=f==fin[k];} }
   if(o&&nw)mixed++; else if(o)oldf++; else newf++; if(o&&!req){e3++;} if(o)again++; }
  if(changes<1||changes>1) e3++;
  if(e1||e2||e3){ bad++; if(bad<9)printf("mode %d gap %d offset %d: game %d stored %d file %d changes %d\n",mode,gap,off,e1,e2,e3,changes); }
  tests++; }
 printf("%ld tests, %ld bad, %ld hangs; files read during a store: %ld old, %ld new, %ld part old part new; saved again after it: %ld\n",tests,bad,hang,oldf,newf,mixed,again); return bad!=0; }
