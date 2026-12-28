// the eight sounds one after another, 1 s each, 48 kHz s16
#include "Vsound.h"
#include <cstdio>
int main(int c,char**v){auto*t=new Vsound;FILE*f=fopen(v[1],"wb");t->pix=1;t->cmd=0xff;t->reset=1;
 auto tk=[&]{t->clk=0;t->eval();t->clk=1;t->eval();};for(int i=0;i<200;i++)tk();t->reset=0;
 for(int s=0;s<8;s++){t->cmd=0x80|(~s&7);for(int i=0;i<1000;i++)tk();for(int i=0;i<48000;i++){if(i==0)t->cmd&=0x7f;if(i==100)t->cmd|=0x80;for(int k=0;k<128;k++)tk();short a=t->audio;fwrite(&a,2,1,f);}}fclose(f);}
