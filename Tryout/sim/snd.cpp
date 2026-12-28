// snd rom.bin out first last : the sound board alone. Sends each command, writes the register writes and a wav.
// Commands are timed by sound interrupts, so MAME (tools/snd.lua) can be compared one to one.
#include "Vsound.h"
#include "Vsound___024root.h"
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
using namespace std;
int main(int c,char**v){
	vector<unsigned char> rom(0x38020);FILE*f=fopen(v[1],"rb");if(!f||fread(rom.data(),1,rom.size(),f)!=rom.size())return 1;fclose(f);
	string o=v[2];int first=atoi(v[3]),last=atoi(v[4]);Vsound*t=new Vsound;auto r=t->rootp;
	FILE*lg=fopen((o+".snd").c_str(),"w"),*wav=fopen((o+".wav").c_str(),"wb");for(int i=0;i<44;i++)fputc(0,wav);
	auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();};
	t->reset=1;t->ce=0;t->v8=0;t->irq=0;t->latch=0;for(int i=0;i<16384;i++){t->dl_wr=1;t->dl_addr=i;t->dl_data=rom[0xC000+i];tick();}t->dl_wr=0;
	for(int i=0;i<2000;i++){t->ce=(i&7)==7;tick();}t->reset=0;
	long k=0,n=0,wn=0;long next=100;int cmd=first;bool go=true;double wacc=0;vector<long> marks;
	// clock enable every 4th clock is enough for the memories; one line is 96 enables, v8 changes every 8 lines
	for(long e=0;go||k<next;e++){
		t->v8=(e/768)&1;
		for(int i=0;i<4;i++){t->ce=i==3;t->clk=0;t->eval();
			if(i==3){int a=r->sound__DOT__a&0xffff;bool rd=r->sound__DOT__rw;
				if(rd&&a==0xfffa){k++;if(k>=next){
					if(!go)break; if((cmd-first)%2==0||1){}
					static bool z=true; if(z){t->latch=0;t->irq=1;next=k+60;z=false;fprintf(lg,"C 0\n");}
					else{t->latch=cmd;t->irq=1;fprintf(lg,"C %d\n",cmd);marks.push_back(wn);next=k+(cmd>=34?2500:700);cmd++;z=true;if(cmd>last)go=false;}}}
				if(!rd&&(a&~1)==0x4000)fprintf(lg,"%ld %d %02x\n",k,a&1,r->sound__DOT__dout);
				if(t->latch_rd)t->irq=0;
				wacc+=48000;if(wacc>=1500000){wacc-=1500000;short s=t->audio;fwrite(&s,2,1,wav);wn++;}
			}
			t->clk=1;t->eval();}
	}
	auto w4=[&](int x){fwrite(&x,4,1,wav);};auto w2=[&](short x){fwrite(&x,2,1,wav);};rewind(wav);fwrite("RIFF",1,4,wav);w4(36+wn*2);fwrite("WAVEfmt ",1,8,wav);w4(16);w2(1);w2(1);w4(48000);w4(96000);w2(2);w2(16);fwrite("data",1,4,wav);w4(wn*2);
	for(size_t i=0;i<marks.size();i++)fprintf(lg,"M %d %ld\n",first+(int)i,marks[i]);
	return 0;
}
