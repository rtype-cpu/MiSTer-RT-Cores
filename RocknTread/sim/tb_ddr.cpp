// rtl/ddr_share.sv: sample reads and rotation writes against a DDR3 that is busy at random.
#include "Vddr_share.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <deque>
int main(int c,char**v){auto*t=new Vddr_share;srand(c>1?atoi(v[1]):1);t->snd_blocks=15;t->reset=1;struct W{uint32_t a;uint32_t d;bool h;};std::deque<W>w;long bad=0,nr=0,nw=0,maxw=0,wait=0;int lat=-1;uint32_t ra=0;
 auto val=[](uint32_t a){return (a*0x9E3779B97F4A7C15ull)^a;};
 for(long k=0;k<2000000;k++){if(k==5)t->reset=0;
  t->DDRAM_BUSY=rand()%4==0||(k%3000)<120;t->DDRAM_DOUT_READY=0;if(lat>=0&&lat--==0){t->DDRAM_DOUT_READY=1;t->DDRAM_DOUT=val(ra);}
  t->r_we=k>10&&k%8==0;if(t->r_we){W x{(uint32_t)rand()&0x1fffffff,(uint32_t)rand(),(bool)(rand()&1)};t->r_addr=x.a;t->r_din=(uint64_t)x.d<<32|x.d;t->r_be=x.h?0xf0:0x0f;w.push_back(x);}
  t->clk=0;t->eval();
  if(t->DDRAM_RD&&!t->DDRAM_BUSY){if(lat>=0)bad++;ra=t->DDRAM_ADDR;lat=5+rand()%30;if(ra!=0x6000000+t->snd_ra)bad++;}
  if(t->DDRAM_WE&&!t->DDRAM_BUSY){nw++;if(w.empty())bad++;else{W x=w.front();w.pop_front();if(t->DDRAM_ADDR!=x.a||(uint32_t)t->DDRAM_DIN!=x.d||t->DDRAM_BE!=(x.h?0xf0:0x0f))bad++;}}
  if(t->snd_ok){nr++;uint64_t e=t->snd_ra>=15u<<19?~0ull:val(0x6000000+t->snd_ra);if(!t->snd_req||t->snd_rd!=e)bad++;}
  bool ok=t->snd_ok;if((long)w.size()>maxw)maxw=w.size();
  t->clk=1;t->eval();if(ok)t->snd_req=0;else if(!t->snd_req&&rand()%60==0&&k>10){t->snd_req=1;t->snd_ra=rand()&0xffffff;}}
 printf("%ld sample reads, %ld picture writes, longest queue %ld, wrong %ld: %s\n",nr,nw,maxw,bad,bad?"FAIL":"PASS");return bad!=0;}
