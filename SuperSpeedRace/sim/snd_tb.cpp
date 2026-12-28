// snd_tb script frames out.wav: the sound board alone, driven by the snd1 and snd2 lines of a script
#include "Vsound.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <vector>
int main(int c,char**v){
	Vsound t; struct E{int f;char k[16];char x[16];}; std::vector<E> ev; E e; FILE*f=fopen(v[1],"r"); while(fscanf(f,"%d %15s %15s",&e.f,e.k,e.x)==3)ev.push_back(e); fclose(f);
	double CLK=57272727.0; long n=atoi(v[2])/59.39*CLK; size_t i=0; std::vector<short> o; double ph=0,acc=0; long an=0;
	auto clk=[&]{t.clk=0;t.eval();t.clk=1;t.eval();};
	t.run=1; t.snd1=0x2f; t.snd2=0; t.reset=1; for(int k=0;k<200;k++)clk(); t.reset=0;
	for(long k=0;k<n;k++){ if(!(k&1023)){ double fr=k/CLK*59.39; while(i<ev.size()&&ev[i].f<=fr){int x=strtol(ev[i].x,0,0); if(!strcmp(ev[i].k,"snd1"))t.snd1=x; if(!strcmp(ev[i].k,"snd2"))t.snd2=x; i++;} }
		clk(); if(!(k&63)){acc+=(short)t.audio;an++;} ph+=48000/CLK; if(ph>=1){ph-=1;o.push_back(acc/an);acc=an=0;} }
	unsigned b=o.size()*2,h[11]={0x46464952,36+b,0x45564157,0x20746d66,16,0x10001,48000,96000,0x100002,0x61746164,b}; f=fopen(v[3],"wb"); fwrite(h,1,44,f); fwrite(o.data(),2,o.size(),f); fclose(f);
}
