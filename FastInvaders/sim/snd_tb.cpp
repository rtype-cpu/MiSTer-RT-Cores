// snd_tb <out.wav>: each sound alone: fire .6 s, explosion .35 s, spaceship 1 s, march 7 x 5.8 ms on / 5.9 ms off, invader hit .11 s; then all together
#include "Vfi_sound.h"
#include <cstdio>
#include <vector>
#include <cmath>
#include <cstdint>
#include <cstdlib>
using namespace std; static Vfi_sound t; static vector<int16_t> w; static long n=0;
static void clk(){t.clk=0;t.eval();t.clk=1;t.eval();}
static void smp(){ t.ce=1;clk();t.ce=0;for(int i=0;i<7;i++)clk(); if(n++&1)w.push_back((int16_t)t.out); }
static void run(double s,int v){ t.snd=v; for(long i=0;i<(long)(s*96000);i++)smp(); }
static void rep(const char*nm,size_t a){ double q=0;int pk=0;for(size_t i=a;i<w.size();i++){q+=(double)w[i]*w[i];pk=max(pk,abs((int)w[i]));} printf("%-12s rms %6.0f peak %d\n",nm,sqrt(q/(w.size()-a)),pk); }
int main(int c,char**v){ t.rst=1;for(int i=0;i<9;i++)clk();t.rst=0; size_t a;
 run(.5,4); rep("silence",0); a=w.size();run(.6,5);rep("fire",a);run(.4,4); a=w.size();run(.35,6);rep("explosion",a);run(.4,4); a=w.size();run(1,0);rep("spaceship",a);run(.4,4);
 a=w.size();for(int i=0;i<7;i++){run(.0058,12);run(.0059,4);}rep("march",a);run(.4,4); a=w.size();run(.11,20);rep("invader hit",a);run(.4,4); a=w.size();run(.5,27);rep("all",a);run(1,4); a=w.size();run(.3,4);rep("after",a);
 FILE*g=fopen(v[1],"wb");uint32_t b=w.size()*2,x;uint16_t y;fwrite("RIFF",1,4,g);x=b+36;fwrite(&x,4,1,g);fwrite("WAVEfmt ",1,8,g);x=16;fwrite(&x,4,1,g);y=1;fwrite(&y,2,1,g);fwrite(&y,2,1,g);x=48000;fwrite(&x,4,1,g);x=96000;fwrite(&x,4,1,g);y=2;fwrite(&y,2,1,g);y=16;fwrite(&y,2,1,g);fwrite("data",1,4,g);fwrite(&b,4,1,g);fwrite(w.data(),2,w.size(),g);fclose(g); }
