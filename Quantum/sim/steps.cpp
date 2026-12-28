// The core beside MAME, step by step.  steps <rom> <MAME folder> <out folder> <script> [seconds]   env: SW2 (switches), NV (saved scores to begin with), STORE=board (store after the last write), NOWD=1 (no watchdog, as in MAME)
// Each interrupt is taken after the same instruction as in MAME: the same count of data accesses since the last one and
// the same stacked PC. The point is found by trying: the whole state is copied, the interrupt line pulled, and put back.
// Every data access of the program is compared with MAME's list, in order (reads of the vector memory are left out).
#include "Vboard.h"
#include "Vboard___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <string>
#include <vector>
#include <map>
#include <fstream>
#include <sstream>
#include <sys/stat.h>
static Vboard*t; static uint64_t n=0; static const double F=12096000.0;
#define S(x) t->rootp->board__DOT__##x
static unsigned rd(unsigned x){ unsigned i=(x>>1)&2047; bool r1=(x>>14)&1; return ((r1?S(ram_2m__DOT__mem)[i]:S(ram_2n__DOT__mem)[i])<<8)|(r1?S(ram_3m__DOT__mem)[i]:S(ram_3n__DOT__mem)[i]); }
static void wrd(unsigned x,unsigned v){ unsigned i=(x>>1)&2047; if((x>>14)&1){ S(ram_2m__DOT__mem)[i]=v>>8; S(ram_3m__DOT__mem)[i]=v&255; } else { S(ram_2n__DOT__mem)[i]=v>>8; S(ram_3n__DOT__mem)[i]=v&255; } } // "score" in a script: the score of a running game (rev 1 and prototype)
struct wr{ unsigned a; int k; unsigned d; };
static bool ack=false; static unsigned w1,w2,w3; static long cnt=0; static wr W;
static bool rdp=false; static unsigned lastdi;
// one clock. 0 nothing, 2 an access (W), 3 the interrupt vector is read; a read counts when it ends
static int clk(){
	t->clk=1; t->eval(); t->clk=0; t->eval(); n++;
	if(S(as_n)){ ack=false; if(rdp){ rdp=false; W.d=lastdi&((W.k&2?0xff00:0)|(W.k&1?255:0)); cnt++; return 2; } return 0; }
	if(rdp) lastdi=S(cpu_di);
	if(ack||(S(lds_n)&&S(uds_n))||(S(fc)&7)==7) return 0;
	ack=true; unsigned a=((unsigned)S(a)<<1)&0xffffff; bool ram=a<0x400000&&((a>>15)&3)==3; int k=(S(uds_n)?0:2)|(S(lds_n)?0:1);
	if(!S(rw)){ W={a,k,(unsigned)S(cpu_do)&((k&2?0xff00:0)|(k&1?255:0))}; if(ram){ w3=w2; w2=w1; w1=a; } cnt++; return 2; }
	if(a==0x64&&n>2*F) return 3;   // before that the ROM test reads here
	if(ram||(a>=0x840000&&a<0x840040)||(a>=0x900000&&a<0x900200)||(a>>16)==0x94){ rdp=true; W={a,k|4,0}; lastdi=S(cpu_di); }
	return 0;
}
static unsigned stacked(){ unsigned s=std::min(w1,std::min(w2,w3)); return (rd(s+2)<<16)|rd(s+4); }
int main(int c,char**v){
	std::string M=v[2],out=v[3]; mkdir(v[3],0777); double T=c>5?atof(v[5]):1e9;
	t=new Vboard; t->clk=0; t->reset=1; t->pause=0; t->as_mame=1; t->sw1=t->sw2=0; t->sys_n=63; t->flip=t->softer=0; t->h_adj=t->v_adj=0; t->nv_wr=t->nv_hold=0; t->rom_wr=0; t->eval();
	auto raw=[&]{ t->clk=1;t->eval();t->clk=0;t->eval(); };
	{ std::ifstream f(v[1],std::ios::binary); std::string r((std::istreambuf_iterator<char>(f)),{}); for(size_t i=0;i<r.size();i++){ t->rom_addr=i; t->rom_data=(unsigned char)r[i]; t->rom_wr=1; raw(); } t->rom_wr=0; }
	if(getenv("STORE")) S(mame_store)=0;
	if(getenv("SW2")) t->sw2=strtol(getenv("SW2"),0,0);
	if(getenv("NV")){ std::ifstream f(getenv("NV"),std::ios::binary); char b; int i=0; for(;i<256&&f.get(b);i++){ t->nv_addr=i; t->nv_din=b; t->nv_wr=1; raw(); } t->nv_wr=0; if(i!=256){ printf("no saved scores\n"); return 1; } }
	for(int i=0;i<64;i++) raw();
	while((S(div)&63)!=3) raw();
	S(mame_delay)=20; S(div_3k)=1; S(mame_ack)=0; S(mame_irq_n)=1; t->reset=0; n=0;
	struct ir{double t;unsigned pc;long r;}; std::vector<ir> I; { std::ifstream f(M+"/steps.txt"); std::string l; while(std::getline(f,l)){ ir i; if(sscanf(l.c_str(),"%lf %x %ld",&i.t,&i.pc,&i.r)==3) I.push_back(i); } }
	FILE*mw=fopen((M+"/data.bin").c_str(),"rb"); FILE*fw=fopen((out+"/out.raw").c_str(),"wb"); FILE*fe=fopen((out+"/differ.txt").c_str(),"w");
	struct ev{double t;std::string k;double v;}; std::vector<ev> scr; size_t sp=0; { std::ifstream f(v[4]); std::string l; while(std::getline(f,l)){ std::istringstream s(l); ev e; if(s>>e.t>>e.k>>e.v) scr.push_back(e); } }
	double hr=0,vr=0,ha=0,va=0;
	auto inputs=[&](double now){
		while(sp<scr.size()&&scr[sp].t<=now){ auto&e=scr[sp++]; auto b=[&](int i){ t->sys_n=(t->sys_n&~(1<<i))|((e.v?0:1)<<i); };
			if(e.k=="test")b(5); else if(e.k=="c1")b(4); else if(e.k=="c2")b(3); else if(e.k=="s2")b(2); else if(e.k=="s1")b(1); else if(e.k=="c3")b(0);
			else if(e.k=="h")t->track_h+=(int)e.v; else if(e.k=="v")t->track_v+=(int)e.v; else if(e.k=="hr")hr=e.v; else if(e.k=="vr")vr=e.v; else if(e.k=="score")wrd(0x1be38,(unsigned)e.v); }
		ha+=hr/256; va+=vr/256; while(ha>=1){t->track_h=(t->track_h+1)&15;ha-=1;} while(ha<=-1){t->track_h=(t->track_h-1)&15;ha+=1;} while(va>=1){t->track_v=(t->track_v+1)&15;va-=1;} while(va<=-1){t->track_v=(t->track_v-1)&15;va+=1;} };
	std::map<std::string,std::pair<long,long>> R; long nw=0,ball=0,bad=0,wa=0,sync=0,lost=0,late=0,tries=0; long close=0; uint64_t lsnd=0; long pot=0; double maxd=0; long wsum=0,wcnt=0; bool end=false; uint64_t tack=0; bool iack=false; double lateby=0; int streak=0;
	auto name=[](unsigned a){ return std::string(a<0x400000?"program memory":a<0x840000?"vector memory":a<0x900000?"sound chips":a<0x940000?"score memory":a<0x948000?"ball port":a<0x950000?"switches":a<0x958000?"colours":a<0x960000?"control":a<0x968000?"recall":a<0x970000?"list reset":a<0x978000?"list start":"watchdog"); };
	size_t j=0; long prev=0; static Vboard___024root*save=(Vboard___024root*)malloc(sizeof(Vboard___024root));
	bool nowd=getenv("NOWD")!=0;
	auto step=[&]()->int{ // a clock that counts
		if(nowd) S(wd)=0;
		int e=clk();
		if(e==2&&!(W.k&4)&&(W.a>>16)==0x84){ if(n-lsnd<21) close++; lsnd=n; }
		if(e==2){ unsigned char b[6]; if(fread(b,1,6,mw)!=6){ end=true; return e; } wr q={(unsigned)(b[0]<<16|b[1]<<8|b[2]),b[3],(unsigned)(b[4]<<8|b[5])}; nw++; if((W.a==0x940000||q.a==0x1b5fe)&&(q.k&3)==3&&(q.d^W.d)==0xff00&&q.d<256){ ball++; W.d=q.d; } // the open upper half of the ball port: MAME 00, board FF
			if((W.a>>5)==(0x840000>>5)&&W.k==7&&(W.a&31)<16&&q.a==W.a&&q.d==128&&W.d==228){ pot++; W.d=q.d; } // a grounded pin: MAME 128, board 228
			auto&r=R[std::string(W.k&4?"read  ":"write ")+name(W.a)]; r.first++; if(q.a!=(W.a&~1u)||q.k!=W.k||q.d!=W.d){ r.second++; bad++; streak++; if(bad<200) fprintf(fe,"%.7f write %ld interrupt %zu: MAME %06X %d %04X core %06X %d %04X\n",n/F,nw,j,q.a,q.k,q.d,W.a,W.k,W.d); if(streak>1000) end=true; } else streak=0; }
		bool ia=!S(as_n)&&(S(fc)&7)==7;
		if(ia&&!iack){ iack=true; S(mame_irq_n)=1; long want=lround(I[j].t*F)+11-30; if(want<(long)n){ late++; lateby=std::max(lateby,(n-want)/F); tack=n; } else tack=want; }
		if(!ia){ iack=false; S(mame_ack)=0; } else if(n>=tack) S(mame_ack)=1;
		wsum+=(short)t->audio; wcnt++; wa+=48000; if(wa>=(long)F){ wa-=(long)F; short s=(short)lround((double)wsum/wcnt); wsum=wcnt=0; fwrite(&s,2,1,fw); }
		return e; };
	for(;j<I.size()&&!end&&n/F<T;j++){
		long D=I[j].r-prev; prev=I[j].r; bool found=false; int e=0;
		while((cnt<D-40||n/F<I[j].t-60e-6)&&cnt<D-3&&!end&&(e=step())!=3) if(n/F>I[j].t+1) end=true;
		while(!found&&!end&&e!=3&&cnt<=D-3){
			memcpy((void*)save,(void*)t->rootp,sizeof *save); uint64_t sn=n; bool sa=ack,sr=rdp; unsigned sl=lastdi; unsigned s1=w1,s2=w2,s3=w3; long sc=cnt; wr sw=W; tries++;
			S(mame_irq_n)=0; S(mame_ack)=1; int g=0,x=0; long got; while((x=clk())!=3&&cnt<=D&&g<3000) g++;
			found=x==3&&cnt==D&&(stacked()&0xffffff)==I[j].pc&&n/F>I[j].t-3e-6; // a waiting loop passes the same place many times got=x==3?cnt-3:0;
			memcpy((void*)t->rootp,(void*)save,sizeof *save); n=sn; ack=sa; rdp=sr; lastdi=sl; w1=s1;w2=s2;w3=s3; cnt=sc; W=sw;
			if(!found){ if(got>cnt) while(cnt<got&&!end&&e!=3) e=step(); else for(int i=0;i<4&&!end;i++) e=step(); }
		}
		if(end) break;
		S(mame_irq_n)=0; while(!end&&(e=step())!=3) if(n/F>I[j].t+1){ end=true; }
		if(end) break;
		if(found&&cnt==D&&(stacked()&0xffffff)==I[j].pc) sync++; else { lost++; if(lost<50) fprintf(fe,"%.7f interrupt %zu: MAME %06X %ld accesses, core %06X %ld\n",n/F,j,I[j].pc,D,stacked(),cnt); }
		maxd=std::max(maxd,fabs(n/F-I[j].t)); cnt=0; if(I[j].t>5) inputs(I[j].t);
		if(j%1000==0){ printf("%.2f s, %ld interrupts at the same instruction, %ld not, %ld accesses, %ld different, time off %.2f us\n",n/F,sync,lost,nw,bad,maxd*1e6); fflush(stdout); fflush(fw); fflush(fe); }
	}
	fclose(fw); fclose(fe);
	printf("END %s: %.3f s of %.3f s, interrupts %ld of %zu at the same instruction, %ld not; accesses in order %ld, different %ld (and %ld times the open byte of the ball port); largest time difference %.2f us; answers after MAME's %ld (at most %.2f us); %.1f tries an interrupt\n",v[2],n/F,I.back().t,sync,I.size(),lost,nw,bad,ball,maxd*1e6,late,lateby*1e6,(double)tries/(j?j:1));
	printf("  sound chip writes closer than a clock of the chip: %ld\n",close);
	printf("  switch pins read as 228 where MAME has 128: %ld\n",pot);
	{ FILE*f=fopen((out+"/nv.bin").c_str(),"wb"); for(int i=0;i<256;i++) fputc(0xF0|S(nvram__DOT__sav__DOT__mem)[i],f); fclose(f); }
	for(auto&r:R) printf("  %-22s %9ld, %ld different\n",r.first.c_str(),r.second.first,r.second.second);
	return 0;
}
