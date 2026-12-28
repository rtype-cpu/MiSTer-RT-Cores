// The vector generator alone gets the very words that MAME's took, list by list.  vecs <prom 6H> <MAME folder> <vec.txt>
#include "Vavg.h"
#include "Vavg___024root.h"
#define A(x) t->rootp->avg__DOT__##x
#include <cstdio>
#include <vector>
#include <string>
int main(int c,char**v){
	Vavg*t=new Vavg; unsigned char P[256]={0}; FILE*f=fopen(v[1],"rb"); fseek(f,0x14000,0); if(fread(P,1,256,f)!=256) return 1; fclose(f);
	std::vector<std::vector<std::pair<unsigned,unsigned>>> L; f=fopen((std::string(v[2])+"/words.bin").c_str(),"rb"); unsigned char b[4];
	while(fread(b,1,4,f)==4){ unsigned a=b[0]<<8|b[1],d=b[2]<<8|b[3]; if(a==0xffff) L.push_back({}); else if(L.size()) L.back().push_back({a,d}); }
	FILE*o=fopen(v[3],"w"); fprintf(o,"0 L\n"); t->ce=1; t->vgrst=1; t->clk=0; t->eval(); long n=0,words=0,wrong=0,cut=0,over=0; unsigned pd=0;
	auto clk=[&]{ unsigned p=t->paddr; t->pdata=pd; t->clk=1; t->eval(); t->clk=0; t->eval(); pd=P[p]&15; n++; };
	clk(); clk(); t->vgrst=0;
	for(auto&l:L){ size_t k=0; fprintf(o,"0 L\n"); t->vggo=1; clk(); t->vggo=0; t->start=1; t->vdata=l.size()?l[0].second:0; clk(); t->start=0; long g=0; bool ext=false;
		while(t->busy&&!ext&&g++<3000000){
			bool take=A(strobe)&&((A(nx)&7)==1||(A(nx)&7)==3); if(take){ if(k>=l.size()){ ext=true; break; } words++; if(t->vaddr*2u!=l[k].first){ wrong++; } }
			clk(); if(take){ k++; t->vdata=k<l.size()?l[k].second:0; }
			if(t->done_vec) fprintf(o,"0 V %d %d 0 %X %d 0\n",(int)t->x,(int)t->y,(int)t->color,(int)t->z);
			if(t->done_center) fprintf(o,"0 V 0 0 4 0 0 0\n"); }
		if(ext) { cut++; t->stop=1; clk(); t->stop=0; } if(k<l.size()) over++; }
	fclose(o); printf("%zu lists, %ld words, %ld at a wrong address; %ld lists ended by a new start in MAME, %ld ended before MAME's; %ld clocks\n",L.size(),words,wrong,cut,over,n); return 0; }
