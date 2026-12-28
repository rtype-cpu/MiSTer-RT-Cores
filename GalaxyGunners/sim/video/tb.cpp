// tb ram raw first last step: MAME's memory of each frame goes in, the picture must equal MAME's
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <string>
typedef unsigned char u8; typedef std::vector<u8> bytes;
static bytes load(std::string p){ FILE*f=fopen(p.c_str(),"rb"); if(!f){printf("no %s\n",p.c_str());exit(1);} bytes b(65536); fread(b.data(),1,65536,f); fclose(f); return b; }
#define R(x) top->rootp->x
int main(int c,char**v){ int RS1=getenv("RSNAP")?atoi(getenv("RSNAP")):1; int OFF=getenv("OFF")?atoi(getenv("OFF")):1; // the recording shows picture f in the colours of f+1

	Vtop*top=new Vtop; int first=atoi(v[3]),last=atoi(v[4]),step=atoi(v[5]); bool flip=c>6&&atoi(v[6]);
	static const int p0[3]={54,38,22};
	for(int k=0;k<9;k++)for(int p=0;p<3;p++){ bytes b=load(std::string(getenv("ROMS")?getenv("ROMS"):"/w/roms/")+"gg"+std::to_string(p0[p]+k)+".bin");
		for(int o=0;o<65536;o++){ int row=k<<14|o>>2, g=o&3, byte=p<2?g*2+p:8+g; unsigned a=row*8+byte/2; auto&w=R(top__DOT__m__DOT__mem)[1<<21|a]; w=byte&1?(w&0xff)|b[o]<<8:(w&0xff00)|b[o]; } }
	FILE*fr=fopen(v[1],"rb"),*fp=fopen(v[2],"rb"); const long RS=0x8000+0x200+0x2800+0x10000, PS=352*256*4; bytes ram(RS),pic(PS),next(PS); int pf=-1;
	std::vector<unsigned short> got(352*256); long t=0; int n=0,good=0,late=0; long worst=0,wsum=0;
	auto clk=[&]{ top->ce_pix=t%6==0; top->rom_req=t%24==3; top->rom_addr=t*7&0x1ffff; top->clk=1; top->eval(); top->clk=0; top->eval(); t++; };
	top->flip=flip; while(!top->ready) clk();
	for(int f=first;f<=last+step;f+=step){ pic=next;
		fseek(fr,f*RS,0); if(fread(ram.data(),1,RS,fr)!=(size_t)RS)break; fseek(fp,(long)((f+OFF)/RS1)*PS,0); fread(next.data(),1,PS,fp); u8 np[512]; fseek(fr,(f+OFF)*RS+0x8000,0); fread(np,1,512,fr); memcpy(&ram[0x8000],np,512);
		while(!top->vbl_start) clk();          // just before the tables are read
		u8*pal=&ram[0x8000],*sp=&ram[0x8200],*s2=&ram[0xaa00];
		for(int i=0;i<256;i++){ R(top__DOT__v__DOT__pal_l__DOT__mem)[i]=pal[i*2]; R(top__DOT__v__DOT__pal_h__DOT__mem)[i]=pal[i*2+1]; }
#define L(k) for(int i=0;i<1024;i++) R(top__DOT__v__DOT__list__BRA__##k##__KET____DOT__ram__DOT__mem)[i]=sp[i*8+k];
		L(0)L(1)L(2)L(3)L(4)
		for(int i=0;i<1024;i++) R(top__DOT__v__DOT__indx__DOT__mem)[i]=sp[0x2000+i];
#define O(k) for(int i=0;i<256;i++) R(top__DOT__v__DOT__offs__BRA__##k##__KET____DOT__ram__DOT__mem)[i]=sp[0x2400+i*4+k]; for(int i=0;i<16384;i++) R(top__DOT__v__DOT__offs__BRA__##k##__KET____DOT__ram2__DOT__mem)[i]=s2[i*4+k];
		O(0)O(1)O(2)O(3)
		clk(); long t0=t,busy=0; while(!top->vblank||t-t0<100){ clk(); if(R(top__DOT__v__DOT__ds)) busy=t-t0; }
		if(busy>worst)worst=busy;
		int q=0; bool hb=1; int x=0,y=-1;
		while(top->vblank){ clk(); }
		// first pixel of the picture is out now, one every 6 clocks
		while(!top->vbl_start && q<352*256){ if(!top->hblank&&!top->vblank) got[q++]=top->rgb; for(int i=0;i<6;i++){ clk(); if(top->late) late++; if(R(top__DOT__v__DOT__ds)) busy=t-t0; } }
		if(busy>worst)worst=busy;
		std::swap(pf,f); if(pf==first){ std::swap(pf,f); pf=f; continue; } int bad=0,fx=-1; for(int i=0;i<352*256;i++){ int j=flip?352*256-1-i:i; int e=(pic[j*4+2]>>3)<<10|(pic[j*4+1]>>3)<<5|pic[j*4]>>3; if(e!=got[i]){ if(!bad)fx=i; bad++; } }
		n++; if(!bad)good++; else if(n-good<6) printf("frame %d: %d pixels differ, first %d,%d; got %d pixels\n",f,bad,fx%352,fx/352,q);
		if(c>7&&n==1){ FILE*o=fopen(v[7],"wb"); for(auto p:got){ u8 b[3]={(u8)((p>>10)<<3),(u8)((p>>5&31)<<3),(u8)((p&31)<<3)}; fwrite(b,1,3,o);} fclose(o); }
		std::swap(pf,f); pf=f;
	}
	printf("%d frames, %d equal; longest drawing %ld of %d clocks; late %d; sdram errors %d\n",n,good,worst,512*262*6,late,R(top__DOT__m__DOT__bad));
}
