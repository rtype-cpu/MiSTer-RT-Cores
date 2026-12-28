// The whole core with the MiSTer's side of the bus, as Main_MiSTer uses it: ROMs by index 0, scores by index 4, switches by index 254,
// buttons and mouse by commands 02 and 04, the menu, and the scores read back when the core asks for it (command 3C, upload by index 4).
// menu <rom> <out folder> <seconds> [events file or -] [score file to begin with]
// events: time name value.  c1 c2 c3 s1 s2: buttons; ball x y: one packet of the mouse; osd 1/0: the menu; pic 0: a picture (<time>.ppm); ram 0: the memories; play 1/0: the player that sees the particles
#include "Vmenu.h"
#include "Vmenu___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <iterator>
#include <functional>
#include <algorithm>
#include <sys/stat.h>
#ifndef FAST
#define FAST 0
#endif
static const double F=FAST?12096000:48384000;
static Vmenu*t; static uint64_t n=0; static std::string out; static double T0=0;
#define B(x) t->rootp->menu__DOT__emu__DOT__board__DOT__##x
#define E(x) t->rootp->menu__DOT__emu__DOT__##x
static std::vector<unsigned char> frame,shown; static int px=0,py=0; static bool ovs=false,ohs=false; static uint64_t frames=0; static long resets=0,irqs=0; static bool ors=false,oir=true;
static void clk(){ t->clk=1; t->eval(); t->clk=0; t->eval(); n++;
	bool r=B(in_reset); if(r&&!ors) resets++; ors=r; bool i=B(irq_n); if(!i&&oir) irqs++; oir=i;
#if !FAST
	if(t->ce){ if(t->vs&&!ovs){ shown.swap(frame); frame.assign(640*240*3,0); py=0; frames++; } if(!t->de&&px){ px=0; py++; } if(t->de&&px<640&&py<240&&frame.size()){ unsigned char*p=&frame[(py*640+px)*3]; p[0]=t->r; p[1]=t->g; p[2]=t->b; px++; } ovs=t->vs; }
#endif
}
static double now(){ return n/F-T0; }
static unsigned rnd=1; static int gap(){ rnd=rnd*1103515245+12345; return 6+((rnd>>16)%20); }   // the time between two words changes
static unsigned word(unsigned d){ t->din=d; for(int i=gap()/4;i>0;i--) clk(); t->strobe=1; clk(); t->strobe=0; for(int i=gap();i>0;i--) clk(); return t->dout; }
static void fpga(std::function<void()> f){ t->fp_enable=1; clk(); f(); for(int i=0;i<4;i++) clk(); t->fp_enable=0; for(int i=gap();i>0;i--) clk(); }
static void io(std::function<void()> f){ t->io_enable=1; clk(); f(); for(int i=0;i<4;i++) clk(); t->io_enable=0; for(int i=gap();i>0;i--) clk(); }
static void send(int idx,const std::string&d){ fpga([&]{ word(0x55); word(idx); }); fpga([&]{ word(0x53); word(0xff); word(0); word(0); }); fpga([&]{ word(0x54); for(unsigned char c:d) word(c); }); fpga([&]{ word(0x53); word(0); }); }
static std::string receive(int idx,int len){ std::string r; fpga([&]{ word(0x55); word(idx); }); fpga([&]{ word(0x53); word(0xaa); word(0); word(0); }); fpga([&]{ word(0x54); for(int i=0;i<len;i++) r+=(char)(word(0)&255); }); fpga([&]{ word(0x53); word(0); }); return r; }
static void status(bool reset){ io([&]{ word(0x1e); word(reset?1:0); for(int i=0;i<7;i++) word(0); }); }
static unsigned joy=0; static void buttons(){ io([&]{ word(0x02); word(joy&0xffff); word(joy>>16); }); }
static void ball(int x,int y){ x=std::max(-255,std::min(255,x)); y=std::max(-255,std::min(255,y)); io([&]{ word(0x04); word(8|(x<0?16:0)|(y<0?32:0)); word(x&255); word(y&255); }); }
static unsigned mem(unsigned x){ unsigned i=(x>>1)&2047; bool r1=(x>>14)&1; return ((r1?B(ram_2m__DOT__mem)[i]:B(ram_2n__DOT__mem)[i])<<8)|(r1?B(ram_3m__DOT__mem)[i]:B(ram_3n__DOT__mem)[i]); }
static std::string slurp(const char*f){ std::ifstream s(f,std::ios::binary); return std::string((std::istreambuf_iterator<char>(s)),{}); }
static void spit(const std::string&f,const std::string&d){ std::ofstream s(out+"/"+f,std::ios::binary); s.write(d.data(),d.size()); }
static std::string name(const char*e){ char b[64]; snprintf(b,64,"%07.2f.%s",now(),e); return b; }
static void ram(){ std::string s; for(unsigned a=0x18000;a<0x1a000;a+=2){} for(unsigned a=0x1b000;a<0x1c000;a+=2){ unsigned v=mem(a); s+=(char)(v>>8); s+=(char)v; } for(int i=0;i<4096;i++){ unsigned v=B(vram__DOT__mem)[i]; s+=(char)(v>>8); s+=(char)v; } spit(name("ram"),s); }
static void picture(){ if(shown.size()) spit(name("ppm"),"P6 640 240 255\n"+std::string((char*)shown.data(),shown.size())); }
#include "menu_play.h"
int main(int c,char**v){
	out=v[2]; mkdir(v[2],0777); double T=atof(v[3]); std::string rom=slurp(v[1]),nv; if(c>5){ nv=slurp(v[5]); if(nv.size()!=256){ printf("the score file has %zu bytes\n",nv.size()); return 1; } }
	struct ev{ double t; std::string k; double a,b; }; std::vector<ev> S; if(c>4&&v[4][0]!='-'){ std::ifstream f(v[4]); std::string l; while(std::getline(f,l)){ std::istringstream s(l); ev e{0,"",0,0}; if(s>>e.t>>e.k){ s>>e.a>>e.b; S.push_back(e); } } }
	t=new Vmenu; t->clk=0; t->osd=t->io_enable=t->fp_enable=t->strobe=0; t->din=0; t->eval(); for(int i=0;i<1000;i++) clk();
	status(true); send(0,rom); printf("ROMs sent, %zu bytes\n",rom.size()); if(nv.size()){ send(4,nv); printf("scores sent, 256 bytes\n"); } send(254,std::string(8,'\0')); status(false); T0=n/F;
	size_t e=0; double poll=.02,tick=.02; bool play=false; int saves=0; std::string last=nv;
	while(now()<T&&!finished){
		while(e<S.size()&&S[e].t<=now()){ auto&x=S[e++]; const char*N[]={"right","left","down","up","s1","s2","c1","c2","c3","test","pause"}; for(int i=0;i<11;i++) if(x.k==N[i]){ if(x.a) joy|=1u<<i; else joy&=~(1u<<i); buttons(); printf("%.3f s: %s %g, joystick %X, inputs %02X, held %d\n",now(),N[i],x.a,E(joystick_0),E(sys_n),(int)E(held)); }
			if(x.k=="ball") ball((int)x.a,(int)x.b); else if(x.k=="osd"){ t->osd=x.a!=0; printf("%.3f s: menu %s, scores of the game so far %u, credits %u\n",now(),x.a?"opened":"closed",mem(0x1be38),mem(0x1bd84)); } else if(x.k=="pic") picture(); else if(x.k=="ram") ram(); else if(x.k=="play") play=x.a!=0; }
		if(now()>=poll){ poll+=.02; unsigned r=0; io([&]{ r=word(0x3c); }); if((r&255)==1){ int idx=r>>8; std::string d=receive(idx,256); char b[32]; snprintf(b,32,"saved_%d.nvm",++saves); spit(b,d); int diff=0; for(size_t i=0;i<256;i++) diff+=last.size()!=256||last[i]!=d[i]; last=d; printf("%.3f s: the core asked for a save of index %d, menu open %d; %d bytes new, %s\n",now(),idx,(int)t->osd,diff,b); fflush(stdout); } }
		if(now()>=tick){ tick+=.02; if(play) player(); }
		for(int i=0;i<2000;i++) clk();
	}
	picture(); ram(); printf("END %s: %.2f s, %llu clocks, %llu pictures, %ld interrupts, %ld resets, %d saves, last score %u\n",v[1],now(),(unsigned long long)n,(unsigned long long)frames,irqs,resets,saves,mem(0x1be38)); return 0;
}
