#include "Vtms9995.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main(int c,char**v){ static unsigned char m[0x10000]; FILE*f=fopen(v[1],"rb");fread(m,1,0x7000,f);fclose(f);
 for(int i=0;i<0x7000;i++){unsigned b=m[i],r=0;for(int k=0;k<8;k++)r|=((b>>k)&1)<<(7-k);m[i]=r;}
 auto*t=new Vtms9995; FILE*o=fopen(v[2],"w"); t->int1=0;t->nmi=0;t->ready=1;t->cru_in=0;t->reset=1; long n=atol(v[3]);
 for(long i=0;i<n;i++){ if(i==80)t->reset=0; t->ce=(i%16)==0; t->clk=0;t->eval(); t->din=m[t->addr]; t->eval();
  bool w=t->wr_stb; int a=t->addr,d=t->dout; t->clk=1;t->eval(); if(w&&!t->reset&&a>=0xe000&&a<0xf000){m[a]=d; fprintf(o,"%04X %02X\n",a,d);} }
 fclose(o);}
