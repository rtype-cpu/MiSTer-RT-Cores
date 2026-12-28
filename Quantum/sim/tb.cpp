// Quantum board simulation.
// tb <rom image> <seconds> <out folder> [name=value ...]
//   script=file   lines "seconds name value": s1 s2 c1 c2 c3 test (1: pressed), h v (add to the ball's counters), hr vr (counts a second)
//   sw1= sw2=     switches       mame=1 as_mame   flip=1 soft=1
//   shot=N        a picture file every N pictures (shot0: from this time)
//   vec=a-b,c-d   list of drawn lines in these times (vec.txt)
//   loops=1       state at the start of every main loop (loops.bin, loops.txt)
//   lists=file    memory for the vector generator, one record of 8216 bytes for each picture (lists.lua), with loop.rom
//   nv=file       contents of the non-volatile memory
//   wav=1         sound, 48 kHz
#include "Vboard.h"
#include "Vboard___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <algorithm>
#include <string>
#include <vector>
#include <map>
#include <fstream>
#include <sstream>
#include <sys/stat.h>
static Vboard *t; static uint64_t n=0; 
#ifndef FAST
#define FAST 0
#endif
static const double F=FAST?12096000.0:48384000.0;
#define R t->rootp
#define S(x) R->board__DOT__##x
static inline void clk(){ t->clk=1; t->eval(); t->clk=0; t->eval(); n++; }
int main(int c,char**v){
	std::map<std::string,std::string> o; for(int i=4;i<c;i++){ std::string s=v[i]; auto e=s.find('='); o[s.substr(0,e)]=s.substr(e+1); }
	auto num=[&](const char*k,double d){ return o.count(k)?atof(o[k].c_str()):d; };
	std::string out=v[3]; mkdir(out.c_str(),0777); double T=atof(v[2]);
	t=new Vboard; t->clk=0; t->reset=1; t->pause=0; t->as_mame=num("mame",0); t->sw1=(int)num("sw1",0); t->sw2=(int)num("sw2",0);
	t->sys_n=63; t->flip=num("flip",0); t->softer=num("soft",0); t->h_adj=0; t->v_adj=0; t->nv_wr=0; t->nv_hold=num("hold",0); t->rom_wr=0; t->eval();
	std::vector<unsigned char> rom; { std::ifstream f(v[1],std::ios::binary); rom.assign(std::istreambuf_iterator<char>(f),{}); }
	for(size_t i=0;i<rom.size();i++){ t->rom_addr=i; t->rom_data=rom[i]; t->rom_wr=1; clk(); } t->rom_wr=0;
	if(o.count("nv")){ std::ifstream f(o["nv"],std::ios::binary); char b; for(int i=0;i<256&&f.get(b);i++){ t->nv_addr=i; t->nv_din=b; t->nv_wr=1; clk(); } t->nv_wr=0; }
	for(int i=0;i<64;i++) clk();
	while((S(div)&63)!=(FAST?3:0)) clk();
	{ int d=(int)num("dly",8)+16; S(mame_delay)=d&31; S(div_3k)=1; }   // -16 to 15 clocks of 12 MHz
	t->reset=0; n=0; int ephase=(int)num("eph",t->as_mame?1:-1);
	struct ev{double t;std::string k;double v;}; std::vector<ev> scr; size_t sp=0;
	if(o.count("script")){ std::ifstream f(o["script"]); std::string l; while(std::getline(f,l)){ std::istringstream s(l); ev e; if(s>>e.t>>e.k>>e.v) scr.push_back(e); } }
	std::vector<std::pair<double,double>> win; if(o.count("vec")){ std::stringstream s(o["vec"]); std::string w; while(std::getline(s,w,',')){ double a,b; sscanf(w.c_str(),"%lf-%lf",&a,&b); win.push_back({a,b}); } }
	FILE*fv=win.size()?fopen((out+"/vec.txt").c_str(),"w"):0; bool von=false;
	bool loops=num("loops",0); FILE*fl=loops?fopen((out+"/loops.txt").c_str(),"w"):0,*fb=loops?fopen((out+"/loops.bin").c_str(),"wb"):0;
	FILE*fi=loops?fopen((out+"/irq.txt").c_str(),"w"):0; FILE*fw=0; if(num("wav",0)){ fw=fopen((out+"/out.raw").c_str(),"wb"); }
	int shot=num("shot",0); double shot0=num("shot0",0); std::vector<unsigned char> img(640*240*3); int px=0,py=-1; long frames=0; bool ovb=true,ohb=true,ohs=false,ovs=false,as_old=true; uint64_t lasths=0,lastvs=0,lines=0; double hr=0,vr=0,ha=0,va=0; double wa=0; long maxpass=0,pass0=0; bool obusy=false; long zero=0, vecs=0;
	int irqs=0; bool oirq=true; int resets=0; bool ors=false;
	// inputs change at the start of an interrupt, so that they can be the same in MAME; hr, vr: counts in 256 interrupts
	auto inputs=[&](double now){
			while(sp<scr.size()&&scr[sp].t<=now){ auto&e=scr[sp++]; auto b=[&](int i){ t->sys_n=(t->sys_n&~(1<<i))|((e.v?0:1)<<i); };
				if(e.k=="test")b(5); else if(e.k=="c1")b(4); else if(e.k=="c2")b(3); else if(e.k=="s2")b(2); else if(e.k=="s1")b(1); else if(e.k=="c3")b(0);
				else if(e.k=="h")t->track_h+=(int)e.v; else if(e.k=="v")t->track_v+=(int)e.v; else if(e.k=="hr")hr=e.v; else if(e.k=="vr")vr=e.v; }
			ha+=hr/256; va+=vr/256; while(ha>=1){t->track_h=(t->track_h+1)&15;ha-=1;} while(ha<=-1){t->track_h=(t->track_h-1)&15;ha+=1;} while(va>=1){t->track_v=(t->track_v+1)&15;va-=1;} while(va<=-1){t->track_v=(t->track_v-1)&15;va+=1;}
	};
	bool iack=false; uint64_t t0=0; int e0=0; long hit=0,miss=0; std::vector<double> mirq; bool as_mame=t->as_mame; uint64_t tack=0; long mo=(long)num("mo",11),dtack=(long)num("dtack",0); // dtack: clocks from the answer to the read of the vector
	if(o.count("irq")){ std::ifstream f(o["irq"]); std::string l; while(std::getline(f,l)) mirq.push_back(atof(l.c_str())); }
	bool inirq=false,ack=false; int nirq=0;
	uint64_t N=(uint64_t)(T*F);
	std::vector<unsigned char> li; size_t ln=0; long shown=0; if(o.count("lists")){ std::ifstream f(o["lists"],std::ios::binary); li.assign(std::istreambuf_iterator<char>(f),{}); fv=fopen((out+"/vec.txt").c_str(),"w"); von=true; N=~0ull; }
	bool quick=num("quick",0); // lists: the next one right after the one before
	unsigned lastw=0,w1=0,w2=0,w3=0; auto rd=[&](unsigned x)->unsigned{ unsigned i=(x>>1)&2047; bool r1=(x>>14)&1; return ((r1?S(ram_2m__DOT__mem)[i]:S(ram_2n__DOT__mem)[i])<<8)|(r1?S(ram_3m__DOT__mem)[i]:S(ram_3n__DOT__mem)[i]); };
	while(n<N){
		if(ephase>=0&&n==100){ S(cpu__DOT__eCntr)=(S(cpu__DOT__eCntr)+ephase)%10; }
		if(li.size()) S(wd)=0;
		double now=n/F;
		if(!(n&255)){
			if(fv&&li.empty()){ von=false; for(auto&w:win) if(now>=w.first&&now<w.second) von=true; }
		}
		clk();
		if(li.size()&&S(picture__DOT__v)==250&&S(picture__DOT__h)==0&&S(picture__DOT__ph)==0){
			if((ln+1)*8216>li.size()){ if(ln*8216>=li.size()+8216) break; } // one more for the last picture
			else { if(quick) S(picture__DOT__v)=59; unsigned char*p=&li[ln*8216]; for(int i=0;i<4096;i++) S(vram__DOT__mem)[i]=p[i*2]<<8|p[i*2+1]; for(int i=0;i<16;i++) S(colorram)[i]=p[8192+i]; S(control)=p[8208]; S(avg__DOT__halt)=0; }
			ln++; }
		if(S(start)) pass0=n;
		bool busy=S(avg__DOT__run); if(obusy&&!busy){ if(quick){ S(picture__DOT__v)=249; S(picture__DOT__h)=760; } if((long)n-pass0>maxpass) maxpass=n-pass0; } obusy=busy;
		if(S(stop)&&busy) printf("pass given up at %.4f\n",n/F);
		if(S(avg__DOT__done_vec)){ vecs++; if(fv&&von) fprintf(fv,"%.7f V %d %d 0 %X %d %d\n",n/F,(int)S(avg__DOT__x),(int)S(avg__DOT__y),S(colorram)[S(avg__DOT__color)&15],S(avg__DOT__z),S(avg__DOT__scale)); }
		if(S(avg__DOT__done_center)&&fv&&von) fprintf(fv,"%.7f V 0 0 4 0 0 0\n",n/F);
		if(S(start)&&fv&&von) fprintf(fv,"%.7f L\n",n/F);
		S(mame_irq_n)=S(irq_n);
		bool irq=S(irq_n); if(oirq&&!irq) irqs++; oirq=irq;
		bool rs=S(in_reset); if(rs&&!ors) resets++; ors=rs;
		bool as=S(as_n);
		if(!as&&!ack&&!S(lds_n)){ ack=true; unsigned a=(unsigned)S(a)<<1; if(!S(rw)){ w3=w2; w2=w1; w1=a; } lastw=std::min(w1,std::min(w2,w3));
			if(S(rw)&&a==0x64&&n/F>5){ inirq=true; nirq++; if(fi) fprintf(fi,"%.9f %06X %ld\n",n/F,(rd(lastw+2)<<16)|rd(lastw+4),(long)(n-t0)); inputs(n/F); }
			if(!S(rw)&&a==0x978000&&n/F>5){ if(inirq) inirq=false; else if(loops&&nirq){
				unsigned char b[2]; auto w=[&](unsigned x){ unsigned i=(x>>1)&2047; bool r1=(x>>14)&1; return ((r1?S(ram_2m__DOT__mem)[i]:S(ram_2n__DOT__mem)[i])<<8)|(r1?S(ram_3m__DOT__mem)[i]:S(ram_3n__DOT__mem)[i]); };
				fprintf(fl,"%.7f %d %04X\n",n/F,nirq,w(0x1c8fa));
				for(unsigned x=0x1b000;x<0x1d000;x+=2){ int q=w(x); b[0]=q>>8;b[1]=q; fwrite(b,1,2,fb); }
				for(int i=0;i<4096;i++){ int q=S(vram__DOT__mem)[i]; b[0]=q>>8;b[1]=q; fwrite(b,1,2,fb); }
			} }
		}
		if(as){ ack=iack=false; if(as_mame) S(mame_ack)=0; }
		if(!as&&(S(fc)&7)==7&&!iack){ iack=true; t0=n; tack=n; // answer so that the vector is read mo clocks after MAME reads it
			if((size_t)nirq<mirq.size()&&n/F>5){ long want=lround(mirq[nirq]*F)+mo-dtack; if(want<(long)n) { miss++; if(miss<6) printf("interrupt %d at %.6f: MAME is %ld clocks earlier\n",nirq,n/F,(long)n-want); } else { hit++; tack=want; } } }
		if(iack&&as_mame&&n>=tack) S(mame_ack)=1;
		as_old=as;
		if(!FAST&&t->ce_pix){
			if(!t->hblank&&!t->vblank){ if(ohb){ px=0; py++; } if(px<640&&py>=0&&py<240){ auto*p=&img[(py*640+px)*3]; p[0]=t->r;p[1]=t->g;p[2]=t->b; } px++; }
			if(t->vblank&&!ovb){ frames++; if(py!=239||px!=640) printf("picture %ld: %d lines %d dots\n",frames,py+1,px); py=-1;
				if(shot&&n/F>=shot0&&frames%shot==0){ char b[99]; snprintf(b,99,"/p%05ld_%.2f.ppm",frames,n/F); FILE*f=fopen((out+b).c_str(),"wb"); fprintf(f,"P6 640 240 255\n"); fwrite(img.data(),1,img.size(),f); fclose(f);} }
			ovb=t->vblank; ohb=t->hblank;
		}
		if(t->hsync&&!ohs){ lines++; lasths=n; } ohs=t->hsync;
		if(!FAST&&t->vsync&&!ovs){ if(frames==3) printf("vertical period %llu clocks: %.4f Hz, %llu lines: %.3f kHz\n",(unsigned long long)(n-lastvs),F/(n-lastvs),(unsigned long long)lines,F/(n-lastvs)*lines/1000); lastvs=n; lines=0; } ovs=t->vsync;
		if(fw){ wa+=48000; if(wa>=F){ wa-=F; short s=t->audio; fwrite(&s,2,1,fw); } }
	}
	if(mirq.size()) printf("interrupts at MAME's time: %ld, not: %ld\n",hit,miss);
	printf("done: %.1f s, %ld pictures, %d interrupts, %d watchdog resets, longest pass %.2f ms (board: %.2f ms), %ld lines drawn, control %02X\n",T,frames,irqs,resets,maxpass/F*1e3,maxpass/F*4e3,vecs,(int)S(control));
	{ FILE*f=fopen((out+"/nv.bin").c_str(),"wb"); for(int i=0;i<256;i++) fputc(0xF0|S(nvram__DOT__sav__DOT__mem)[i],f); fclose(f); }
	return 0;
}
