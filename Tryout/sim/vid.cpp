// vid rom.bin bg.bin mame-run [turn] : puts MAME's memories into the picture part and compares its picture with MAME's
#include "Vtryout.h"
#include "Vtryout___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
using namespace std;typedef unsigned char u8;
int main(int c,char**v){
	auto rd=[](string n){vector<u8>d;FILE*f=fopen(n.c_str(),"rb");if(!f){printf("no %s\n",n.c_str());exit(1);}fseek(f,0,2);d.resize(ftell(f));rewind(f);if(fread(d.data(),1,d.size(),f)){}fclose(f);return d;};
	auto rom=rd(v[1]),bg=rd(v[2]);string n=v[3];bool turn=c>4&&string(v[4])=="turn";int dump=c>4&&!turn?atoi(v[4]):0;Vtryout*t=new Vtryout;auto r=t->rootp;
	t->p1=t->p2=255;t->start_n=t->coin_n=3;t->service_n=1;t->dsw=0xbf;t->pause=1;t->turn=turn;t->reset=1;
	auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();};
	for(size_t i=0;i<rom.size();i++){t->dl_wr=1;t->dl_addr=i;t->dl_data=rom[i];tick();}t->dl_wr=0;for(int i=0;i<99;i++)tick();t->reset=0;tick();
	for(int i=0;i<16384;i++)r->tryout__DOT__bram__DOT__mem[i]=bg[i];
	FILE*st=fopen((n+".st").c_str(),"rb"),*px=fopen((n+".px").c_str(),"rb");int k,pics=0,badp=0;vector<u8> s(5380),q(256*240*4),p(256*240*4);
	while(fread(&k,4,1,px)==1&&fread(q.data(),1,q.size(),px)==q.size()){
		if(k<1)continue;
		if(fseek(st,(long)(k-1)*5380,0)||fread(s.data(),1,5380,st)!=5380)break;
		for(int i=0;i<2048;i++)r->tryout__DOT__tram__DOT__mem[i]=s[2048+i];
		for(int i=0;i<128;i++){r->tryout__DOT__sra0__DOT__mem[i]=s[4096+i];r->tryout__DOT__sra1__DOT__mem[i]=s[4224+i];}
		for(int i=0;i<1024;i++)r->tryout__DOT__bram__DOT__mem[i]=s[4352+i];
		r->tryout__DOT__ctl0=s[5376];r->tryout__DOT__ctl1=s[5377];r->tryout__DOT__ctl2=s[5378];r->tryout__DOT__flip=s[5379];
		// we are at the start of vblank: one whole picture
		int x=0,y=0;bool ohb=1,ovb=1;long g=0;
		for(;;){bool ce=t->ce_pix;t->clk=0;t->eval();ce=t->ce_pix;t->clk=1;t->eval();if(!ce)continue;bool hb=t->hblank,vb=t->vblank;
			if(!hb&&!vb&&x<256&&y<240){u8*d=&p[(y*256+x)*4];d[2]=t->r;d[1]=t->g;d[0]=t->b;x++;g++;}
			if(hb&&!ohb){if(!vb)y++;x=0;}
			bool e=vb&&!ovb;ohb=hb;ovb=vb;if(e&&g>60000)break;if(e){y=x=0;g=0;}}
		int b=0,fx=-1,fy=-1;for(int i=0;i<61440;i++){int j=turn?61439-i:i;if(memcmp(&p[i*4],&q[j*4],3)){if(!b){fx=i%256;fy=i/256;}b++;}}
		if(k==dump){FILE*f=fopen((n+".dump").c_str(),"wb");fwrite(p.data(),1,p.size(),f);fclose(f);return 0;}
		pics++;if(b){if(badp++<8)printf("  picture %d: %d pixels, first x %d y %d\n",k,b,fx,fy);if(badp==1){FILE*f=fopen((n+".bad").c_str(),"wb");fwrite(p.data(),1,p.size(),f);fwrite(q.data(),1,q.size(),f);fclose(f);}}
	}
	printf("%s: %d pictures, %d different\n",n.c_str(),pics,badp);return 0;
}
