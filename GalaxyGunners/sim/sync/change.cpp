// H Position, V Position and Picture Rate changed at random moments while the picture runs: cut, doubled or missing sync pulses
#include "Vtop.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <random>
int main(int c,char**a){ int N=c>1?atoi(a[1]):1000; bool rate=c>2; std::mt19937 r(7); Vtop*t=new Vtop; t->clk=0; t->h_adj=t->v_adj=t->long_frame=0; t->eval();
	auto clk=[&]{ t->clk=1;t->eval();t->clk=0;t->eval(); }; const long F=512*262; for(long i=0;i<12*F;i++) clk();
	bool ph=t->hsync,pv=t->vsync,h0=0,v0=0; long T=0,hb=0,vb=0,lh=-1,lv=-1,next=r()%(12*F),end=-1; long hs=0,vs=0,bh=0,bv=0,gh=0,gv=0,in=0,moved=0,ih=0,iv=0; int done=0;
	for(;end<0||T<end;T++){ // T counts 48 MHz clocks, 6 a dot; half of the changes in a pulse on purpose
		if(done<N&&T==next){ int k=done%4; if((k==1&&!t->hsync)||(k==2&&!t->vsync)) next++; else { ih+=t->hsync; iv+=t->vsync; int w=r()%4; if(w!=1)t->h_adj=r()&15; if(w!=0)t->v_adj=r()&15; if(rate&&r()%3==0)t->long_frame=r()&1; done++; next=T+1+r()%(12*F); if(done==N) end=T+24*F; } }
		clk();
		if(t->hsync&&!ph){ hs++; if(lh>=0){ long g=T-lh; if(g<6*(512-60)||g>6*(512+60)||g%24) gh++; else if(g!=3072) moved++; } lh=hb=T; h0=1; }
		if(!t->hsync&&ph&&h0&&T-hb!=37*6) bh++;
		if(t->vsync&&!pv){ vs++; if(T!=hb) bv++; if(lv>=0){ long g=T-lv; if(g<3072*(262-13)||g>3072*(272+13)) gv++; } lv=vb=T; v0=1; }
		if(!t->vsync&&pv&&v0&&(T-vb<3*3072-6*60||T-vb>3*3072+6*60||T!=hb)) bv++;
		if((t->hsync&&!t->hblank&&!t->vblank)||(t->vsync&&!t->hblank&&!t->vblank)) in++;
		ph=t->hsync; pv=t->vsync; }
	printf("%s%d changes (%ld inside a line pulse, %ld inside a picture pulse), %ld line pulses, %ld of wrong length, %ld at a wrong distance, %ld moved once; %ld picture pulses, %ld of wrong length, %ld at a wrong distance; %ld clocks of sync in the picture\n",rate?"with Picture Rate: ":"",done,ih,iv,hs,bh,gh,moved,vs,bv,gv,in);
	return bh||bv||gh||gv||in; }
