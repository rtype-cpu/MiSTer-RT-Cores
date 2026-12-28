// coin rom.bin : holds each coin switch and Service for 0.02 to 2 s at random moments and counts the credits, in the title and in a game
#include "Vtryout.h"
#include "Vtryout___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c,char**v){
	const double CLK=12e6; std::vector<unsigned char> rom(0x38020); FILE*f=fopen(v[1],"rb"); if(!f||fread(rom.data(),1,rom.size(),f)!=rom.size()){puts("rom?");return 1;} fclose(f);
	auto t=new Vtryout; auto r=t->rootp; auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();};
	t->p1=t->p2=255;t->start_n=3;t->coin_n=3;t->service_n=1;t->dsw=0xBF;t->pause=0;t->turn=0;t->reset=1;
	for(unsigned i=0;i<rom.size();i++){t->dl_wr=1;t->dl_addr=i;t->dl_data=rom[i];tick();} t->dl_wr=0; for(int i=0;i<200;i++)tick(); t->reset=0;
	auto run=[&](double s){for(long i=0;i<(long)(s*CLK);i++)tick();}; auto&w=r->tryout__DOT__wram__DOT__mem;
	auto put=[&](int x){t->coin_n=~x&3;t->service_n=!(x&4);}; srand48(7); run(3); int bad=0,all=0;
	const double hold[]={.02,.02,.02,.02,.02,.02,.02,.02,.02,.02,.03,.03,.03,.05,.05,.05,.1,.1,.2,.5,1,2}; const char*nm[]={"coin 1","coin 2","service"};
	for(int game=0;game<2;game++){
		if(game){w[0x245]=1;put(1);run(.1);put(0);run(.5);t->start_n=2;run(.3);t->start_n=3;run(6);printf("game started: credits %02x, players word %02x\n",w[0x245],w[0x240]);}
		for(int s=0;s<3;s++){int ok=0,n=0;
			for(double h:hold){w[0x245]=1;w[0x247]=0;run(drand48()*.1+.01);put(1<<s);run(h);int d1=w[0x245]-1;put(0);run(.15);int d=w[0x245]-1;n++;if(d==1)ok++;else printf("  %s held %.2f s: %d credits (%d at release)\n",nm[s],h,d,d1);}
			printf("%s, %s: %d of %d presses gave exactly one credit\n",game?"in a game":"title",nm[s],ok,n);all+=n;bad+=n-ok;}}
	printf("presses %d, wrong %d\n",all,bad);
}
