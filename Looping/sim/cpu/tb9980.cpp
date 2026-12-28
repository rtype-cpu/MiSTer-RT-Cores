#include "Vtms9980.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
#include <cstdlib>
int main(int c,char**v){ static unsigned char m[0x4000]; FILE*f=fopen(v[1],"rb");fseek(f,0x8000,0);fread(m,1,0x3800,f);fclose(f);
 auto*t=new Vtms9980; FILE*o=fopen(v[2],"w"); t->irq=0;t->ready=1;t->cru_in=0;t->reset=1; long n=atol(v[3]);
 for(long i=0;i<n;i++){ if(i==50)t->reset=0; t->ce=(i%8)==0; t->clk=0;t->eval(); t->din=m[t->addr&0x3fff]; t->eval();
  bool w=t->wr_stb; int a=t->addr&0x3fff,d=t->dout; t->clk=1;t->eval(); if(w&&!t->reset){m[a]=a>=0x3800?d:m[a]; if(a>=0x3800&&a<0x3c00)fprintf(o,"%04X %02X\n",a,d);} }
 fclose(o);}
