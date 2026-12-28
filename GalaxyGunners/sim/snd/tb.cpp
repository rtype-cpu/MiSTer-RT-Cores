// tb name frames: sound processor and YM2151 get the commands of a MAME recording at the same times.
// Compares the YM2151 writes (order, values, time) and writes the sound at 48 kHz.
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <vector>
#include <string>
// TR=1: writes to the variables 44-4F, for the fading
int main(int c,char**v){ setvbuf(stdout,0,_IOLBF,0); std::string d=std::string("/w/out/")+v[1]+"/m"; double end=atoi(v[2])/60.0;
	bool hold=getenv("OLDWR")==0; unsigned pend=0; long nd=0,nop=0,nobusy=0,lost=0,over=0; int yreg=0,lreg=0,ldat=0; double lastd=-1,mingap=1; bool lk=getenv("LOCK")!=0; double sclk=getenv("SCLK")?atof(getenv("SCLK")):7.9955; struct E{double t;int a,d;size_t n=0;}; std::vector<E> cmd,ym,me; char s[200],w[20]; FILE*f=fopen((d+".log").c_str(),"r"); long tt; int a,b;
	while(fgets(s,200,f)) if(sscanf(s,"%ld %19s %x %x",&tt,w,&a,&b)==4){ if(!strcmp(w,"ym")) ym.push_back({tt/16e6,a&1,b}); else if(!strcmp(w,"reg")&&(a&3)==2) cmd.push_back({tt/16e6,0,b,ym.size()}); }
	Vtop*top=new Vtop; f=fopen("/w/roms/gg20.bin","rb"); u_int8_t rom[65536]; fread(rom,1,65536,f); for(int i=0;i<65536;i++) top->rootp->top__DOT__rom[i]=rom[i];
	top->reset=1; for(int i=0;i<400;i++){ top->sclk^=1; top->yclk^=1; top->p1=i>>1&1; top->eval(); } top->reset=0;
	double ts=0,ty=0,ta=0; const double ps=1/(sclk*1e6),py=1/3e6,pa=1/48e3; size_t k=0; double gap=0; int nh=0,wh=0; long ny=0; FILE*fo=fopen((d+".core.pcm").c_str(),"wb"); bool tr=getenv("TR")!=0; unsigned lsa=0; long idle=0,tot=0;
	while(ts<end){
		if(ts<=ty){ if(k<cmd.size()&&nh==0&&(lk?me.size()>=cmd[k].n&&ts>gap:cmd[k].t<=ts)){ top->latch=cmd[k].d; nh=3; k++; gap=ts+1e-4; } top->nmi=nh>0; if(nh)nh--;
			top->sclk=0; top->eval(); if(tr&&ts>12.9&&!top->rootp->top__DOT__sio&&(top->rootp->top__DOT__swr||top->rd)&&top->sa>=0x44&&top->sa<0x50) printf("%s %.5f %02x %02x\n",top->rd?"r":"w",ts,top->sa,top->rd?top->rootp->top__DOT__ram[top->sa]:top->sdout); lsa=top->sa; bool we=top->we; if(we){ me.push_back({ts,(int)top->sa&1,top->sdout}); if(wh) over++; top->ym_wr=1; top->ym_a0=top->sa&1; top->ym_d=top->sdout; wh=1; } top->sclk=1; top->eval(); ts+=ps; }
		else { top->p1=ny&1; top->yclk=0; top->eval();
			// what the chip does with each data write: does it set busy, and does its slot (cur) come by before the next data write
			auto need=[&](int g,int d){ unsigned n=0; auto a=[&](int c){ n|=1u<<(c&31); }; int q=(g>>3&3)<<3|(g&7); if(g==8){ for(int o=0;o<4;o++) a(o<<3|(d&7)); } else if(g>=0x40) switch(g>>5){ case 2: a(q+1); a(q+5); break; case 3: a(q+6); break; case 4: a(q+1); a(q+2); break; case 5: a(q+1); a(q+6); break; default: a(q); a(q+1); } return n; };
			if(pend&&top->p1) pend&=~(1u<<top->rootp->top__DOT__ym__DOT__u_mmr__DOT__u_reg__DOT__cur);
			if(wh==1&&top->ym_a0){ if(pend){ lost++; if(lost<6) printf("%.5f s: register %02x=%02x lost\n",ts,lreg,ldat); } nd++; if(yreg>=0x40||yreg==8) nop++; if(lastd>=0&&ts-lastd<mingap) mingap=ts-lastd; lastd=ts; lreg=yreg; ldat=top->ym_d; pend=need(yreg,ldat); wh=2; } else if(wh==1){ yreg=top->ym_d; wh=2; }
			top->yclk=1; top->eval(); if(wh&&(!hold||top->p1)){ if(top->ym_a0&&!(top->rootp->top__DOT__ym_q&128)) nobusy++; top->ym_wr=0; wh=0; } ny++; ty+=py; }
		if(ts>ta){ short o=((short)top->left+(short)top->right)/2; fwrite(&o,2,1,fo); ta+=pa; }
	}
	printf("%s: %ld data writes to the chip, %ld did not set busy; %ld of them for operators and key on, %ld lost before their slot; %ld writes overwritten while held; shortest time between data writes %.1f us\n",v[1],nd,nobusy,nop,lost,over,mingap*1e6);
	auto pair=[](std::vector<E>&x){ std::vector<E> r; int g=0; for(auto&e:x) if(!e.a) g=e.d; else r.push_back({e.t,g,e.d}); return r; };
	auto A=pair(me),B=pair(ym); size_t n=0; while(n<B.size()&&B[n].t<end-0.05) n++; if(A.size()<n) n=A.size();
	if(getenv("SHOW")) for(size_t i=0;i<n;i+=atoi(getenv("SHOW"))) printf("%zu %.5f %02x=%02x MAME %.5f %02x=%02x\n",i,A[i].t,A[i].a,A[i].d,B[i].t,B[i].a,B[i].d);
	// the order of a music step and a command of the same moment depends on microseconds, so also per register (key on: per channel)
	std::vector<std::vector<int>> ra(4096),rb(4096); auto key=[](E&e){ return e.a==8?256+(e.d&7):e.a; };
	for(size_t i=0;i<A.size();i++) ra[key(A[i])].push_back(A[i].d); for(auto&e:B) rb[key(e)].push_back(e.d);
	if(getenv("DUMP")){ FILE*o=fopen((d+".pairs").c_str(),"w"); for(auto&e:A) fprintf(o,"c %.5f %02x %02x\n",e.t,e.a,e.d); for(auto&e:B) fprintf(o,"m %.5f %02x %02x\n",e.t,e.a,e.d); for(auto&e:cmd) fprintf(o,"x %.5f %02x\n",e.t,e.d); fclose(o); }
	int rbad=0,regs=0; long rn=0; for(int r=0;r<4096;r++) if(rb[r].size()||ra[r].size()){ regs++; size_t m=std::min(ra[r].size(),rb[r].size()); if(m>4) m-=2; for(size_t i=0;i<m;i++){ rn++; if(ra[r][i]!=rb[r][i]){ rbad++; if(rbad<6) printf("register %03x value %zu: %02x, MAME %02x\n",r,i,ra[r][i],rb[r][i]); break; } } }
	printf("%s: %d registers, %ld values in order, %d registers with a difference\n",v[1],regs,rn,rbad);
	int bad=0; double mx=0,sum=0; for(size_t i=0;i<n;i++){ if(A[i].a!=B[i].a||A[i].d!=B[i].d){ if(bad++<1) printf("write %zu at %.4f s: %02x=%02x, MAME %02x=%02x at %.4f\n",i,A[i].t,A[i].a,A[i].d,B[i].a,B[i].d,B[i].t); } double e=A[i].t-B[i].t; if(fabs(e)>fabs(mx))mx=e; sum+=e; }
	printf("%s: tempo %.4f of MAME\n",v[1],(B[n-1].t-B[0].t)/(A[n-1].t-A[0].t)); printf("%s: %zu commands, %zu register writes compared, %d different; time difference mean %.2f ms, most %.2f ms; core wrote %zu, MAME %zu\n",v[1],k,n,bad,sum/n*1e3,mx*1e3,A.size(),B.size());
}
