// Every H and V Position at both picture rates: length and place of both syncs
#include "Vtop.h"
#include "verilated.h"
#include <cstdio>
#include <set>
int main(){ Vtop*t=new Vtop; int bad=0,n=0; t->clk=0; t->h_adj=t->v_adj=t->long_frame=0;
	auto pix=[&]{ do{ t->clk=1;t->eval();t->clk=0;t->eval(); }while(!t->ce); };
	for(int L=0;L<2;L++) for(int V=0;V<16;V++) for(int H=0;H<16;H++){ int lines=L?272:262,fr=512*lines;
		t->long_frame=L;t->v_adj=V;t->h_adj=H; for(int i=0;i<3*fr;i++) pix();
		// one picture from the start of the vertical blanking, twice
		bool pv=t->vblank; for(;;){ pix(); if(t->vblank&&!pv) break; pv=t->vblank; }
		std::set<int> hp,hw,vw; int hr=-1,vr=-1,hact=0,vact=0,vs=0,ali=0,first=-1; bool h=t->hsync,v=t->vsync; int nh=0; 
		for(int i=0;i<3*fr;i++){ if(t->hsync&&!h){ if(hr>=0)hp.insert(i-hr); hr=i; nh++; } if(!t->hsync&&h&&hr>=0) hw.insert(i-hr); 
			if(t->vsync&&!v){ if(vr>=0&&i-vr!=fr) ali++; vr=i; if(first<0)first=i; vs++; if(i!=hr) ali++; } if(!t->vsync&&v&&vr>=0) vw.insert(i-vr);
			h=t->hsync; v=t->vsync; if(!t->hblank&&!t->vblank){ hact+=t->hsync; vact+=t->vsync; } pix(); }
		bool ok=hp==std::set<int>{512}&&hw==std::set<int>{37}&&vw==std::set<int>{1536}&&!hact&&!vact&&vs==3&&!ali&&nh==3*lines; n++;
		if(!ok) bad++;
		if(!H||!ok&&H==1) printf("%s V %2d H %2d: %s vsync starts %.1f lines after the picture, length %d, picture dots in vsync %d, in hsync %d, lines %d\n",L?"57.4":"59.6",V>7?V-16:V,H>7?H-16:H,ok?"ok ":"BAD",first/512.,vw.empty()?0:*vw.begin(),vact/3,hact/3,nh/3); }
	printf("%d settings, %d bad\n",n,bad); }
