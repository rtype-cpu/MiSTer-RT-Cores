// Pauses and coins with the board's own timing.
// pause <rom> p <seconds> <pauses> [seed]   the same game twice, once with random pauses: every clock of the game must be the same
// pause <rom> c <presses of each button> [seed]   random presses of the three coin buttons, some pauses: one credit each
// env: SW2 (switches), KEEP=1: the credits are not taken away after each round, so they run into the limit; only restarts and lost counts matter then
#include "Vgame.h"
#include "Vgame___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <fstream>
#include <iterator>
#include <string>
#include <vector>
#include <algorithm>
#ifndef FAST
#define FAST 1
#endif
static const double F=FAST?12096000:48384000;
#define B(t,x) t->rootp->game__DOT__board__DOT__##x
static void clk(Vgame*t){ t->clk=1; t->eval(); t->clk=0; t->eval(); }
static Vgame* make(const char*rom){ auto*t=new Vgame; t->clk=0; t->reset=1; t->pause=0; t->joy=0; t->sw2=getenv("SW2")?strtol(getenv("SW2"),0,0):0; t->rom_wr=0; t->eval(); std::ifstream f(rom,std::ios::binary); std::string r((std::istreambuf_iterator<char>(f)),{});
	for(size_t i=0;i<r.size();i++){ t->rom_addr=i; t->rom_data=(unsigned char)r[i]; t->rom_wr=1; clk(t); } t->rom_wr=0; for(int i=0;i<64;i++) clk(t); t->reset=0; return t; }
static double rnd(){ return rand()/(RAND_MAX+1.0); }
static double len(){ return 0.02*pow(100,rnd()); }   // 0.02 to 2 s
static unsigned word(Vgame*t,unsigned x){ unsigned i=(x>>1)&2047; bool r1=(x>>14)&1; return ((r1?B(t,ram_2m__DOT__mem)[i]:B(t,ram_2n__DOT__mem)[i])<<8)|(r1?B(t,ram_3m__DOT__mem)[i]:B(t,ram_3n__DOT__mem)[i]); }
int main(int c,char**v){
	if(v[2][0]=='p'){
		double T=atof(v[3]); int np=atoi(v[4]); srand(c>5?atoi(v[5]):1); Vgame*a=make(v[1]),*b=make(v[1]);
		struct ev{ long t; int bit; bool on; }; std::vector<ev> E; std::vector<std::pair<double,double>> P; // coins
		auto press=[&](double t,double d,int bit){ E.push_back({(long)(t*F),bit,true}); E.push_back({(long)((t+d)*F),bit,false}); };
		for(double t=7;t<T-1;){ double d=len()*.5; int k=rand()%3; press(t,d,6+k); P.push_back({t,d}); t+=d+.3+rnd(); }
		press(10,.1,4); for(double t=11;t<T-1;){ double d=.05+rnd()*.6; press(t,d,rand()%4); t+=d+rnd()*.1; }
		std::sort(E.begin(),E.end(),[](const ev&x,const ev&y){return x.t<y.t;});
		std::vector<std::pair<long,long>> Q; int inpress=0; for(int i=0;i<np;i++){ double t; if(i%3==0){ auto&p=P[rand()%P.size()]; t=p.first+rnd()*p.second; inpress++; } else t=.2+rnd()*(T-.4); Q.push_back({(long)(t*F),(long)((.0005*pow(600,rnd()))*F)}); }
		Q.push_back({(long)(T*.6*F),(long)(12*F)}); std::sort(Q.begin(),Q.end());
		size_t e=0,q=0; long bad=0,acc=0,done=0,heldc=0,lit=0,ra=0,rb=0,irq=0,hbad=0; unsigned joy=0; bool oa=false,ob=false,as0=true,ir0=true; 
		for(long n=0;n<(long)(T*F);n++){
			while(e<E.size()&&E[e].t<=n){ if(E[e].on) joy|=1u<<E[e].bit; else joy&=~(1u<<E[e].bit); e++; }
			a->joy=b->joy=joy; clk(a); bool fresh=false;
			if(q<Q.size()&&Q[q].first<=n){ long L=Q[q].second; while(q<Q.size()&&Q[q].first<=n) q++; b->pause=1; clk(b); if(!b->held) hbad++;   // this clock still belongs to the game
				long k=0; auto w0=word(b,0x1bd84); for(;k<L;k++){ clk(b); heldc++; if(B(b,bb)) lit++; } b->pause=0; while(b->held){ clk(b); heldc++; if(++k>L+20*F){ hbad++; break; } } if(word(b,0x1bd84)!=w0) hbad++; done++; fresh=true; } // the read register follows the memories in a pause, too: up to one clock earlier than without
			else clk(b);
			// both have done the same number of game clocks now
			bool as=B(a,as_n); if(!as&&as0) acc++; as0=as; bool ir=B(a,irq_n); if(!ir&&ir0) irq++; ir0=ir;
			if(B(a,a)!=B(b,a)||as!=B(b,as_n)||B(a,cpu_do)!=B(b,cpu_do)||(!fresh&&B(a,cpu_di)!=B(b,cpu_di))||B(a,rw)!=B(b,rw)||ir!=B(b,irq_n)||B(a,lds_n)!=B(b,lds_n)||B(a,snd1)!=B(b,snd1)||B(a,snd2)!=B(b,snd2)){ if(bad++<5) printf("different at %.7f s of the game, %s: address %06X %06X, read %04X %04X, written %04X %04X, strobes %d%d%d%d %d%d%d%d, sound %d %d, %d %d\n",n/F,fresh?"first clock after a pause":"later",B(a,a)<<1,B(b,a)<<1,B(a,cpu_di),B(b,cpu_di),B(a,cpu_do),B(b,cpu_do),B(a,as_n),B(a,rw),B(a,irq_n),B(a,lds_n),B(b,as_n),B(b,rw),B(b,irq_n),B(b,lds_n),B(a,snd1),B(b,snd1),B(a,snd2),B(b,snd2)); if(bad>2000000) break; }
			bool x=B(a,in_reset),y=B(b,in_reset); if(x&&!oa)ra++; if(y&&!ob)rb++; oa=x; ob=y;
		}
		printf("%s: %.0f s of the game, %ld accesses, %ld interrupts; %ld pauses, %d of them in a coin press, %.2f s in all; clocks of the game that differ %ld, wrong pauses %ld; resets without %ld, with pauses %ld; credits %u %u; clocks with a lit beam in the pauses %ld\n",v[1],T,acc,irq,done,inpress,heldc/F,bad,hbad,ra,rb,word(a,0x1bd84),word(b,0x1bd84),lit);
		return bad||hbad;
	}
	int N=atoi(v[3]); srand(c>4?atoi(v[4]):1); Vgame*t=make(v[1]); long n=0,rs=0; int mw=0,ow=0; long H[16]={}; bool o=false; auto run=[&](double s){ for(long k=(long)(s*F);k>0;k--){ clk(t); n++; int w=B(t,wd); if(n>8*F&&w<128){ if(w>mw) mw=w; if(w<ow&&ow<128) H[ow/8]++; ow=w; } bool x=B(t,in_reset); if(x&&!o)rs++; o=x; } }; run(9);
	bool keep=getenv("KEEP")!=0; long wd0=rs; int left[3]={N,N,N},tot=0,got=0,bad=0,inp=0; double shortest=9,longest=0;
	while(left[0]||left[1]||left[2]){ // a round: about nine presses, on all three buttons at once, and a check of the credits
		struct ev{ double t; int bit; bool on; }; std::vector<ev> E; int want=0; double end=0;
		for(int k=0;k<3;k++){ double x=rnd()*.3; for(int i=0;i<3&&left[k];i++){ double d=len(); shortest=std::min(shortest,d); longest=std::max(longest,d); E.push_back({x,6+k,true}); E.push_back({x+d,6+k,false}); x+=d+.03+rnd()*.4; left[k]--; want++; end=std::max(end,x); } }
		std::sort(E.begin(),E.end(),[](const ev&a,const ev&b){return a.t<b.t;}); unsigned c0=word(t,0x1bd84); double now=0;
		bool pz=rand()%2; double pa=rnd()*end,pb=pa+.1+rnd()*.8; if(pz){ E.push_back({pa,99,true}); E.push_back({pb,99,false}); std::stable_sort(E.begin(),E.end(),[](const ev&a,const ev&b){return a.t<b.t;}); bool in=false; double s[32]={}; for(auto&e:E){ if(e.bit==99){in=e.on;} else if(e.on) s[e.bit]=in?1:0; else if(in&&s[e.bit]==1) inp++; } }
		for(auto&e:E){ run(e.t-now); now=e.t; if(e.bit==99) t->pause=e.on; else if(e.on) t->joy|=1u<<e.bit; else t->joy&=~(1u<<e.bit); }
		run(.9); int d=(int)word(t,0x1bd84)-(int)c0; tot+=want; got+=d; if(rs!=wd0){ printf("restart by the watchdog before %.2f s, credits were %u, now %u\n",n/F,c0,word(t,0x1bd84)); wd0=rs; if(keep) run(9); }
		if(keep){ printf("%.1f s: %d presses, credits %u to %u\n",n/F,want,c0,word(t,0x1bd84)); fflush(stdout); continue; } if(d!=want){ bad++; printf("round at %.2f s: %d presses, %d credits (before %u)\n",n/F,want,d,c0); }
		unsigned i=(0x1bd84>>1)&2047; B(t,ram_2n__DOT__mem)[i]=0; B(t,ram_3n__DOT__mem)[i]=0; run(.05); 
	}
	printf("%s: %d presses of each coin button, %.3f to %.3f s long, %d of them completely inside a pause: %d presses, %d credits, %d rounds wrong, %.0f s, %ld resets\n",v[1],N,shortest,longest,inp,tot,got,bad,n/F,rs);
	printf("longest time without a touch of the watchdog: %.1f ms of 86.7; how often, in steps of 5.4 ms:",mw/128.*86.7); for(long h:H) printf(" %ld",h); printf("\n");
	return bad;
}
