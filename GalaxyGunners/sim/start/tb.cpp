// tb old_bl old_cl lock_us pictures [glitch]: start of the SDRAM chip. The PLL locks after lock_us, the ROM is loaded from 1 ms on through the loader with gaps, every byte is
// compared, then the game runs. Each program and picture word is compared with the ROM. glitch: 60 pictures into the game the chip loses its mode for once,
// 20 pictures later the ROM is loaded again
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <deque>
#include <string>
#include <vector>
typedef unsigned char u8; typedef std::string S; typedef unsigned long long u64;
#define G(x) top->rootp->top__DOT__g__DOT__##x
#define C(x) top->rootp->top__DOT__chip__DOT__##x
int main(int c,char**v){ setvbuf(stdout,0,_IOLBF,0); Vtop*top=new Vtop; int bl=atoi(v[1]),cl=atoi(v[2]),lock=atoi(v[3]),pics=atoi(v[4]); bool gl=c>5;
	std::vector<S> list={"03","02","01","20"}; for(int i=0;i<9;i++) for(int b:{54,38,22}) list.push_back(std::to_string(b+i));
	std::vector<u8> rom; for(auto&n:list){ FILE*f=fopen(("/w/roms/gg"+n+".bin").c_str(),"rb"); if(!f){printf("no gg%s\n",n.c_str());return 1;} size_t o=rom.size(); rom.resize(o+65536); if(fread(&rom[o],1,65536,f)!=65536) printf("short gg%s\n",n.c_str()); fclose(f); }
	std::vector<unsigned short> ex(1<<21); std::vector<u8> known(1<<21);
	auto place=[&](size_t a,int&w,int&b){ int n=(a>>16)-4; if(n<0){ w=a>>1; b=a&1; return; } int k=n/3,p=n%3,o=a&65535,g=o&3,x=p<2?g*2+p:8+g; w=(k<<14|o>>2)*8+x/2; b=x&1; };
	for(size_t a=0x40000;a<rom.size();a++){ int w,b; place(a,w,b); ex[w]|=rom[a]<<(b*8); known[w]=1; }
	long t=0,pw=0,pbad=0,gw=0,gbad=0; std::deque<unsigned> q; int fr=0; bool vb=false; u64 h=1469598103934665603ull; int nmi=0,no=0,said=0;
	auto clk=[&]{ if(t<9){ C(old_bl)=bl; C(old_cl)=cl; } top->clk=1; top->eval(); top->clk=0; top->eval(); t++;
		if(G(sdram__DOT__gfx_ack)) q.push_back(G(sdram__DOT__ga));
		if(G(sdram__DOT__gfx_ok)&&!q.empty()){ unsigned g=q.front(); q.pop_front(); for(int i=0;i<6;i++){ unsigned x=G(sdram__DOT__gfx_q)[i/2]>>(i&1?16:0)&0xffff; if((g|i)<ex.size()&&known[g|i]){ gw++; gbad+=x!=ex[g|i]; } } } };
	auto step=[&]{ if(!top->download&&!top->ext_reset&&G(game__DOT__ce_main)&&G(game__DOT__t3)&&G(game__DOT__s_rom)&&G(game__DOT__rd)){ unsigned a=G(game__DOT__a); int o=(a>>16)==1?a-0x10000:(a>>16)==2?a-0x10000:0x20000+(a&65535); pw++; if(G(game__DOT__din)!=rom[o]){ pbad++; if(said++<3) printf("program %05x: %02x, ROM %02x\n",a,G(game__DOT__din),rom[o]); } }
		clk(); if(t%6==1){ if(!top->hblank&&!top->vblank) h=(h^top->rgb)*1099511628211ull; if(top->vblank&&!vb) fr++; vb=top->vblank; }
		if(G(game__DOT__nmi_cnt)==3&&no!=3) nmi++; no=G(game__DOT__nmi_cnt); };
	unsigned sd=5; auto rnd=[&]{ sd=sd*1103515245u+12345u; return sd>>16; };
	auto load=[&]{ top->download=1; for(int i=0;i<100;i++) clk(); long w0=t; while(top->ioctl_wait&&t-w0<100000) clk(); printf("the loader waits %ld us\n",(t-w0)/48);
		for(size_t a=0;a<rom.size();a++){ top->ioctl_addr=a; top->ioctl_dout=rom[a]; top->ioctl_wr=1; clk(); top->ioctl_wr=0; int k=0; do clk(); while(top->ioctl_wait&&++k<100000); int gap=2+(rnd()%64?0:rnd()%100); while(gap--) clk(); }
		for(int i=0;i<200;i++) clk(); long bad=0; for(size_t a=0;a<rom.size();a++) if(a<0x30000||a>=0x40000){ int w,b; place(a,w,b); unsigned m=C(mem)[(a<0x40000?0:1<<22)|w]; if((m>>(b*8)&255)!=rom[a]) bad++; }
		printf("loaded %zu bytes (%zu to the SDRAM), %ld wrong; rules broken so far %u\n",rom.size(),rom.size()-65536,bad,C(bad)); top->download=0; q.clear(); };
	auto sum=[&](const char*n){ u64 r=1469598103934665603ull; auto&m=G(game__DOT__ram__DOT__mem); for(int i=0;i<0x7e00;i++) r=(r^m[i])*1099511628211ull; { char p[99]; sprintf(p,"/w/out/ram_%s_%d_%d.bin",n,bl,cl); for(char*x=p;*x;x++) if(*x==32) *x=95; FILE*f=fopen(p,"wb"); fwrite(&m[0],1,0x7e00,f); fclose(f); } printf("RESULT %s old burst %d latency %d lock %d us: %d pictures, %d interrupts, program %ld words %ld wrong, pictures %ld words %ld wrong, hash %016llx %016llx, before the clock %u, broken %u, slow chips %u, early %u\n",n,bl,cl,lock,fr,nmi,pw,pbad,gw,gbad,h,r,C(hard)[20],C(bad),C(tight),C(early)); pw=pbad=gw=gbad=0; fr=nmi=0; h=1469598103934665603ull; };
	top->ext_reset=0; top->glitch=0; top->download=0; top->pll_locked=lock==0; top->p1=top->p2=0xff; top->dsw1=0xff; top->dsw2=0xf9; top->ioctl_wr=0;
	top->clk=0; top->eval(); // the initial values are set here, the old mode comes after them
	for(long i=0;i<lock*48L;i++) clk(); top->pll_locked=1; while(t<48000) clk();
	load(); while(fr<pics) step(); sum("start");
	if(gl){ int f=fr; top->glitch=1; for(int i=0;i<480;i++) step(); top->glitch=0; while(fr<f+20) step(); sum("mode lost"); load(); while(fr<pics) step(); sum("loaded again"); }
	top->final(); return 0; }
