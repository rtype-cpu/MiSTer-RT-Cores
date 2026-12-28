// The position is changed at random moments: every sync whole, never in the picture; and the dot around ce_pix
#include "Vpicture.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
int main(int c,char**v){ Vpicture*t=new Vpicture; int N=atoi(v[1]); srand(7); t->beam=0; t->flip=0; t->softer=0; t->h_adj=t->v_adj=0; t->clk=0; t->eval();
	const long L=770*4,P=L*262; long n=0,hs=0,vs=0,badw=0,badv=0,over=0,badp=0,cut=0,took=0,late=0,edge=0,lit=0,ces=0,badce=0; bool oh=false,ov=false; long h0=-1,v0=-1,hend=0; int lines=0; long nextch=P*3; int done=0; int hv=0,vv=0; long line=0,takenat=-1,odd=0;
	auto pix=[&]{ return (unsigned)t->r<<24|(unsigned)t->g<<16|(unsigned)t->b<<8|t->hblank<<3|t->vblank<<2|t->hsync<<1|t->vsync; };
	unsigned p1=0,p2=0; bool c1=false,c2=false; long lastact=0; long place=0; int pv=0; long frames=0; bool act=false,shiftseen=false;
	while(done<N||n<nextch+P*2){
		if(done<N&&n>=nextch){ t->h_adj=hv=rand()&15; t->v_adj=vv=rand()&15; done++; nextch=n+1+(long)(rand()/(RAND_MAX+1.0)*P*2.2); }
		if((n&7)==0){ t->beam=(rand()&3)==0; t->x=(rand()%800-400)<<20; t->y=(rand()%500-250)<<20; t->color=rand()&15; t->z=rand()&15; }
		if(n%(P*5+77)==0) t->flip=rand()&1;
		t->clk=1; t->eval(); t->clk=0; t->eval(); n++;
		unsigned p=pix(); if(c1&&!c2){ ces++; if(p2!=p1||p!=p1) badce++; if(p1>>8) lit++; } p2=p1; p1=p; c2=c1; c1=t->ce_pix;
		bool h=t->hsync,vsn=t->vsync,a=!t->hblank&&!t->vblank; if(a&&(h||vsn)) over++;
		if(n>P*2){
			if(h&&!oh){ if(h0>=0){ long d=n-h0; if(d!=L){ if(d>=L-60&&d<=L+60&&act==false&&!shiftseen){ odd++; shiftseen=true; } else badp++; } } h0=n; hs++; if(vsn) lines++; }
			if(!h&&oh){ if(h0>=0&&n-h0!=57*4) badw++; hend=n; }
			if(vsn&&!ov){ if(v0>=0){ long d=n-v0; if(d<P-L*13||d>P+L*13) badv++; } v0=n; vs++; shiftseen=false; }
			if(!vsn&&ov&&v0>=0){ if(n-v0!=3*L) badv++; }
			if(vsn!=ov&&!(h&&!oh)) edge++;
		}
		oh=h; ov=vsn; act=a;
	}
	printf("%d changes, %.0f pictures: %ld line syncs (%ld not 57 dots, %ld at a wrong distance, %ld once shifted by a new position), %ld picture syncs (%ld not three lines or missing), %ld clocks with sync in the picture, %ld picture sync edges away from a line sync\n",done,(double)n/P,hs,badw,badp,odd,vs,badv,over,edge);
	printf("%ld dots (%ld lit), %ld where the picture or a sync changes in the clocks around ce_pix\n",ces,lit,badce); return badw||badp||badv||over||edge||badce; }
