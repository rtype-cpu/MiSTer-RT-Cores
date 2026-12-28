// tb rom.bin script gameframes outprefix [step=N] [dsw=HH] [turn=1] [wav=1] [pz=N : N random pauses] [hv=N : N random changes of the H/V position] [seed=N] [life=1 : log of restarts, interrupts and pauses of the sound in <out>.life]
// Script lines: <game frame> <port> <bits held, hex>   ports: p1 p2 sys (bits as on the board, 1 = pressed), m<addr> writes RAM
// A game frame is counted where the program adds one to $86, at the end of its work.
#include "Vtryout.h"
#include "Vtryout___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <map>
using namespace std;
#ifdef QUICK
const double CLK=12e6;
#else
const double CLK=48e6;
#endif
struct Ev{long k;int port;int val;int ad;};
int main(int c,char**v){
	map<string,string> o; for(int i=5;i<c;i++){string s=v[i];auto p=s.find('=');o[s.substr(0,p)]=s.substr(p+1);}
	long step=o.count("step")?atol(o["step"].c_str()):0, frames=atol(v[3]); int dsw=o.count("dsw")?strtol(o["dsw"].c_str(),0,16):0xBF;
	vector<unsigned char> rom(0x38020); FILE*f=fopen(v[1],"rb"); if(!f||fread(rom.data(),1,rom.size(),f)!=rom.size()){puts("rom?");return 1;} fclose(f);
	vector<Ev> ev; if((f=fopen(v[2],"r"))){char l[200];while(fgets(l,200,f)){long k;char p[9];unsigned x;if(l[0]!='#'&&sscanf(l,"%ld %8s %x",&k,p,&x)==3){int ad=0;if(!strncmp(p,"m",1))ad=strtol(p+1,0,16);ev.push_back({k,ad?3:!strcmp(p,"p1")?0:!strcmp(p,"p2")?1:2,(int)x,ad});}}fclose(f);}
	Vtryout*t=new Vtryout; auto r=t->rootp; string pre=v[4];
	auto put=[&](int port,int x){ if(port==0)t->p1=~x; else if(port==1)t->p2=~x; else {t->start_n=~x&3;t->service_n=!(x&4);t->coin_n=~(x>>3)&3;} };
	put(0,0);put(1,0);put(2,0);t->dsw=dsw;t->turn=o.count("turn")?1:0;t->pause=0;t->reset=1;
	auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();};
	for(unsigned i=0;i<rom.size();i++){t->dl_wr=1;t->dl_addr=i;t->dl_data=rom[i];tick();} t->dl_wr=0; for(int i=0;i<200;i++)tick(); t->reset=0;
	FILE*st=fopen((pre+".st").c_str(),"wb"),*px=step?fopen((pre+".px").c_str(),"wb"):0,*lg=fopen((pre+".log").c_str(),"w"),*ym=fopen((pre+".ym").c_str(),"w"),*wav=o.count("wav")?fopen((pre+".wav").c_str(),"wb"):0;
	if(wav){for(int i=0;i<44;i++)fputc(0,wav);}
	vector<unsigned char> pic(256*240*3); int x=0,y=0; bool ohb=1,ovb=1,ovs=0,ohs=0; long k=0,vf=0,cyc=0,vcyc=0; size_t ei=0; int old86=0; bool sold=false; long scyc=0,wn=0; double wacc=0;
	bool want=false; long wantk=0; long lastvs=0,lasths=0,n=0,lines=0; double fps=0,khz=0; int ac=0; long nmis=0; bool onmi=0;
	// checks of every clock: sync pulses whole, lines and frames of the right length, outputs only change with ce_pix
	long pz=o.count("pz")?atol(o["pz"].c_str()):0,hv=o.count("hv")?atol(o["hv"].c_str()):0,pzn=0,hvn=0,cutb=0,perb=0,offb=0,edgeb=0,nh=0,nv=0,pzlen=0; srand48(o.count("seed")?atol(o["seed"].c_str()):1);
	const long PX=CLK/6e6,LINE=384*PX,FRAME=LINE*272; long total=frames*FRAME,npz=pz?FRAME*20+lrand48()%(total/pz):-1,epz=-1,nhv=hv?lrand48()%FRAME:-1; bool chs=0,cvs=0; long chr=-1,cvr=-1,sh=0,sv=0;
	FILE*life=o.count("life")?fopen((pre+".life").c_str(),"w"):0; long mrst=0,srst=0,mnmi=0,mirq=0,cmds=0,lost=0,late=0,v8n=0,snmi=0,sirqs=0,lastw=0,lasta=0,lastl=0; int v8p=0,quiet=0; bool ov8=1;
	while(k<frames){
		if(n==npz){t->pause=1;pzn++;double e=drand48()*7;long len=1+(long)pow(10,e)%(long)(CLK/2);pzlen+=len;epz=n+len;npz=-1;}
		if(n==epz){t->pause=0;epz=-1;if(pzn<pz)npz=n+1+lrand48()%(2*FRAME*(frames-20)/pz);}
		if(n==nhv){t->h_adj=lrand48()&15;t->v_adj=lrand48()&15;hvn++;nhv=hvn<hv?n+1+lrand48()%(2*FRAME):-1;}
		// look at the bus just before the clock edge
		t->clk=0;t->eval();
		if(r->tryout__DOT__ce_m){cyc++;
			if(r->tryout__DOT__mw){int a=r->tryout__DOT__ma&0xffff,d=r->tryout__DOT__mdo;
				if(a==0x86&&d==((old86+1)&255)){ // game frame
					auto&w=r->tryout__DOT__wram__DOT__mem;
					k++; for(int i=0;i<2048;i++)fputc(i==0x86?d:w[i],st);
					fwrite(&r->tryout__DOT__tram__DOT__mem[0],1,2048,st);fwrite(&r->tryout__DOT__sra0__DOT__mem[0],1,128,st);fwrite(&r->tryout__DOT__sra1__DOT__mem[0],1,128,st);fwrite(&r->tryout__DOT__bram__DOT__mem[0],1,1024,st);
					unsigned char g[4]={r->tryout__DOT__ctl0,r->tryout__DOT__ctl1,r->tryout__DOT__ctl2,r->tryout__DOT__flip};fwrite(g,1,4,st);
					fprintf(lg,"%ld vf=%ld busy=%ld\n",k,vf,cyc-vcyc);
					while(ei<ev.size()&&ev[ei].k<=k){if(ev[ei].port==3)w[ev[ei].ad]=ev[ei].val;else put(ev[ei].port,ev[ei].val);ei++;}
					if(step&&k%step==0){want=true;wantk=k;}
				}
				if(a==0x86)old86=d;
				if(a==0xe414)fprintf(ym,"L %02x k=%ld\n",d,k);
			}
		}
		if(r->tryout__DOT__ce_s){ // sound bus
			scyc++; if(!r->tryout__DOT__sound__DOT__rw){int a=r->tryout__DOT__sound__DOT__a&0xffff;if((a&~1)==0x4000&&r->tryout__DOT__ce_s)fprintf(ym,"%d %02x\n",a&1,r->tryout__DOT__sound__DOT__dout);}
			if(wav){wacc+=48000;if(wacc>=1500000){wacc-=1500000;short s=t->audio;fwrite(&s,2,1,wav);wn++;}}
		}
		if(life){
			// a processor fetching its reset vector is a restart; each interrupt raised has to be followed by its vector fetch
			if(r->tryout__DOT__ce_m){int a=r->tryout__DOT__ma&0xffff;
				if(a==0xfffc){mrst++;fprintf(life,"main restart k=%ld t=%.4f\n",k,n/CLK);} if(a==0xfffa){mnmi++;fprintf(life,"coin interrupt k=%ld t=%.4f\n",k,n/CLK);} if(a==0xfffe){mirq++;fprintf(life,"main irq/brk k=%ld\n",k);}
				if(r->tryout__DOT__mw&&a==0xe414){cmds++;if(r->tryout__DOT__sound__DOT__irq){lost++;fprintf(life,"command over an unread one k=%ld t=%.4f\n",k,n/CLK);}}}
			bool v8=r->tryout__DOT__sound__DOT__v8; if(ov8&&!v8){if(v8p>0){late++;fprintf(life,"sound interrupt not taken k=%ld t=%.4f\n",k,n/CLK);}v8p=1;v8n++;} ov8=v8;
			if(r->tryout__DOT__ce_s){int a=r->tryout__DOT__sound__DOT__a&0xffff;
				if(a==0xfffc){srst++;fprintf(life,"sound restart k=%ld t=%.4f\n",k,n/CLK);} if(a==0xfffa){snmi++;v8p=0;} if(a==0xfffe)sirqs++;
				if(!r->tryout__DOT__sound__DOT__rw&&(a&~1)==0x4000){if(n-lastw>CLK/4)fprintf(life,"no chip write for %.3f s until k=%ld t=%.4f\n",(n-lastw)/CLK,k,n/CLK);lastw=n;}
				int s=(short)t->audio; if(abs(s-quiet)>24){if(n-lasta>CLK/4)fprintf(life,"silence of %.3f s until k=%ld t=%.4f\n",(n-lasta)/CLK,k,n/CLK);lasta=n;quiet=s;}}
			if(n-lastl>=CLK*5){lastl=n;fflush(life);fflush(lg);fflush(st);fflush(ym);if(px)fflush(px);}
		}
		bool ce=t->ce_pix; bool hb=t->hblank,vb=t->vblank,hs=t->hsync,vs=t->vsync; unsigned char pr=t->r,pg=t->g,pb=t->b;
		unsigned o0=pr|pg<<8|pb<<16|hb<<24|vb<<25|hs<<26|vs<<27;
		if(hs&&!chs){if(chr>=0){long d=n-chr-LINE;if(d){if(d%PX||labs(d)>15*PX)perb++;else sh++;}}chr=n;nh++;}
		if(!hs&&chs&&chr>=0&&n-chr!=32*PX)cutb++;
		if(vs&&!cvs){if(cvr>=0){long d=n-cvr-FRAME;if(d){if(d%LINE||labs(d)>15*LINE)perb++;else sv++;}}cvr=n;nv++;}
		if(!vs&&cvs&&cvr>=0&&n-cvr!=3*LINE)cutb++;
		if((hs&&!hb)||(vs&&!vb))edgeb++;
		chs=hs;cvs=vs;
		t->clk=1;t->eval();n++;
		if(!ce&&(t->r|t->g<<8|t->b<<16|t->hblank<<24|t->vblank<<25|t->hsync<<26|(unsigned)t->vsync<<27)!=o0)offb++;
		if(r->tryout__DOT__nmi&&!onmi)nmis++; onmi=r->tryout__DOT__nmi;
		if(ce){
			// the picture is what stood there just before the edge
			if(!hb&&!vb&&y<240&&x<256){unsigned char*p=&pic[(y*256+x)*3];p[0]=pr;p[1]=pg;p[2]=pb;x++;}
			if(hb&&!ohb){if(!vb)y++;x=0;}
			if(vb&&!ovb){vf++;vcyc=cyc;y=0;x=0; if(want){fwrite(&wantk,4,1,px);fwrite(pic.data(),1,pic.size(),px);want=false;}}
			if(hs&&!ohs){khz=CLK/1e3/(n-lasths);lasths=n;} if(vs&&!ovs){fps=CLK/(n-lastvs);lastvs=n;}
			ohb=hb;ovb=vb;ohs=hs;ovs=vs;
		}
	}
	if(wav){auto w4=[&](int x){fwrite(&x,4,1,wav);};auto w2=[&](short x){fwrite(&x,2,1,wav);};rewind(wav);fwrite("RIFF",1,4,wav);w4(36+wn*2);fwrite("WAVEfmt ",1,8,wav);w4(16);w2(1);w2(1);w4(48000);w4(96000);w2(2);w2(16);fwrite("data",1,4,wav);w4(wn*2);}
	printf("frames %ld raster %ld  %.3f kHz %.3f Hz  nmi %ld\n",k,vf,khz,fps,nmis);
	printf("pauses %ld (%.1f s in all)  position changes %ld (H moved %ld, V moved %ld)\nsync: %ld lines, %ld frames, cut pulses %ld, wrong lengths %ld, sync outside blanking %ld clocks; outputs changed without ce_pix %ld times\n",pzn,pzlen/CLK,hvn,sh,sv,nh,nv,cutb,perb,edgeb,offb);
	if(life)printf("seconds %.1f  restarts main %ld sound %ld (start-up counts 1)  coin interrupts raised %ld taken %ld  main irq %ld\ncommands %ld, sound irqs taken %ld, commands over an unread one %ld\nsound interrupts raised %ld taken %ld, late or lost %ld\n",n/CLK,mrst,srst,nmis,mnmi,mirq,cmds,sirqs,lost,v8n,snmi,late);
	return 0;
}
