// rig rom out seconds [pauses=N] [seed=N] [coins=hold ms,...] [play=1]
// controls.sv and board.sv together. Prints the credits; out.h: hash of the RAM at each picture, writes to the audio board, dial
#include "Vrig.h"
#include "Vrig___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <map>
#include <vector>
#include <algorithm>
using namespace std;
#define P(x) (t->rootp->rig__DOT__board__DOT__##x)
int main(int argc,char**argv){
	map<string,string>o;for(int i=4;i<argc;i++){string s=argv[i];size_t e=s.find('=');o[s.substr(0,e)]=s.substr(e+1);}
	double secs=atof(argv[3]);long long end=secs*32e6;auto*t=new Vrig;t->dsw=0xdf;
	auto tick=[&]{t->clk=1;t->eval();t->clk=0;t->eval();};
	FILE*f=fopen(argv[1],"rb");vector<unsigned char>rom(0x11000);if(!f||fread(rom.data(),1,rom.size(),f)!=rom.size())return 1;fclose(f);
	t->reset=1;for(size_t i=0;i<rom.size();i++){t->rom_a=i;t->rom_d=rom[i];t->rom_wr=1;tick();}t->rom_wr=0;for(int i=0;i<64;i++)tick();t->reset=0;
	struct E{long long c;int what,v;};vector<E>ev;struct H{int b,ms;long long a,z;};vector<H>pr; // in clocks of the game
	auto at=[](double s){return (long long)(s*32e6);};
	if(o.count("coins")){double s=4;for(int b=0;b<3;b++)for(char*q=strdup(o["coins"].c_str()),*k=strtok(q,",");k;k=strtok(0,",")){int ms=atoi(k);H h{b,ms,at(s)+b*77777+ms*999,0};h.z=h.a+at(ms/1e3);pr.push_back(h);s+=ms/1e3+0.7;}}
	if(o.count("play")){double s=4;for(int i=0;i<8;i++){H h{i&1,60+i*13,at(s),0};h.z=h.a+at(h.ms/1e3);pr.push_back(h);s+=0.45;}}
	for(auto&h:pr){ev.push_back({h.a,0,1<<h.b});ev.push_back({h.z,0,0});}
	if(o.count("play")){ev.push_back({at(9),1,0x40});ev.push_back({at(9.3),1,0});unsigned r=77;for(double s=17;s<secs;s+=0.21){r=r*1103515245+12345;ev.push_back({at(s),1,(int)((r>>16)&0xe)});ev.push_back({at(s+.07),2,(int)((r>>21)&3)});}
		for(int i=0;i<3;i++){double s=20+i*3;ev.push_back({at(s),0,1});ev.push_back({at(s+.2),0,0});pr.push_back({0,200,at(s),at(s+.2)});}}
	stable_sort(ev.begin(),ev.end(),[](const E&a,const E&b){return a.c<b.c;});
	vector<pair<long long,int>>pa;int N=o.count("pauses")?atoi(o["pauses"].c_str()):0;srand(o.count("seed")?atoi(o["seed"].c_str()):1);int inside=0;
	for(int i=0;i<N;i++){long long c;if(i%3==0&&pr.size()){auto&h=pr[rand()%pr.size()];c=h.a+(long long)(rand()/(double)RAND_MAX*at(0.11));inside++;}else c=(long long)(rand()/(double)RAND_MAX*end);
		int l=i%4==0?1+rand()%50:rand()%at(i%4==1?0.6:0.1);pa.push_back({c,l});}
	sort(pa.begin(),pa.end());
	FILE*g=fopen((string(argv[2])+".h").c_str(),"w");size_t ei=0,pi=0;int n=-1,cr=0,oc=0,pul=0;long long c=0,since=0,mn=1e18,mx=0;double tot=0;bool wd=false;
	const int W=(0xebd2-0xb000)/2;
	while(c<end){
		while(ei<ev.size()&&ev[ei].c<=c){auto&e=ev[ei++];if(e.what==0)t->coin_in=e.v;else if(e.what==1)t->btn=e.v;else{t->right=e.v&1;t->left=e.v>>1;}}
		if(pi<pa.size()&&pa[pi].first<=c){t->pause=1;for(int i=0;i<pa[pi].second;i++)tick();tot+=pa[pi].second/32e6;t->pause=0;pi++;}
		tick();c++;
		if(t->coin!=oc){if(t->coin&~oc){since=c;pul++;}if(oc&~t->coin){mn=min(mn,c-since);mx=max(mx,c-since);}oc=t->coin;}
		int k=(P(ram_h__DOT__mem)[W]<<8)|P(ram_l__DOT__mem)[W];
		if(k!=cr){if(c>32000000||k<100){printf("%s%.2f s: credits %d\n","  ",c/32e6,k);}cr=k;}
		if(P(ref_start)){n++;unsigned h=2166136261u;for(int i=0;i<10240;i++){h=(h^P(ram_h__DOT__mem)[i])*16777619u;h=(h^P(ram_l__DOT__mem)[i])*16777619u;}fprintf(g,"F %d %lld %08x %02x\n",n,c,h,t->dial);}
		if(P(aud_wr))fprintf(g,"C %lld %d %02x\n",c,P(eab)&15,P(cpu_do)>>8);
		if(P(wdog)&&!wd)printf("WATCHDOG\n");wd=P(wdog);
	}
	fclose(g);for(auto&h:pr)if(o.count("coins"))printf("  coin %d held %d ms at %.2f s\n",h.b+1,h.ms,h.a/32e6);
	printf("%d pictures, %zu presses, %d pulses of %.1f to %.1f ms, %zu pauses (%d near coin presses) of %.1f s in all\n",n,pr.size(),pul,mn/32e3,mx/32e3,pi,inside,tot);
}
