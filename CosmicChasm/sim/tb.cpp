// tb rom out frames [mame=1] [dsw=hex] [script=file] [coins=file] [pic=N] [wav=1] [smooth=1] [wide=1] [flip=1] [lines=1]
// out.lst: list in RAM at each start; out.ev: events; out.lin: drawn lines; out_N.ppm: every Nth picture; out.wav
#include "Vboard.h"
#include "Vboard___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <map>
using namespace std;
#ifdef NOPIC
#include "Vboard___024root.h"
#define P(x) (t->rootp->board__DOT__##x)
#else
#include "Vboard_board.h"
#include "Vboard_plotter.h"
#define P(x) (B->x)
#endif
#define Q(x) (L->x)
int main(int argc,char**argv){
	map<string,string> o; for(int i=4;i<argc;i++){string s=argv[i];size_t e=s.find('=');o[s.substr(0,e)]=s.substr(e+1);}
	auto num=[&](const char*k,int d){return o.count(k)?atoi(o[k].c_str()):d;};
	string out=argv[2]; int frames=atoi(argv[3]);
	Vboard*t=new Vboard;
#ifndef NOPIC
	auto*B=t->rootp->board; auto*L=B->plotter;
#endif

	struct S{int f,btn,rate,test;}; vector<S> sc; struct C{int f;double dt;int m;}; vector<C> co;
	if(o.count("script")){FILE*f=fopen(o["script"].c_str(),"r");char l[200];while(fgets(l,200,f)){S s;if(sscanf(l,"%d %x %d %d",&s.f,&s.btn,&s.rate,&s.test)==4)sc.push_back(s);}fclose(f);}
	if(o.count("coins")){FILE*f=fopen(o["coins"].c_str(),"r");if(f){char l[200];while(fgets(l,200,f)){C s;if(sscanf(l,"%d %lf %x",&s.f,&s.dt,&s.m)==3)co.push_back(s);}fclose(f);}}
	t->as_mame=num("mame",0);t->smooth=num("smooth",0);t->wide=num("wide",0);t->flip=num("flip",0);t->loud_sq=num("loud",0);
	t->dsw=o.count("dsw")?strtol(o["dsw"].c_str(),0,16):0xdf;
	t->reset=1;t->pause=0;t->clk=0;t->eval();
	auto tick=[&](){t->clk=1;t->eval();t->clk=0;t->eval();};
	FILE*f=fopen(argv[1],"rb");vector<unsigned char>rom(0x11000);if(!f||fread(rom.data(),1,rom.size(),f)!=rom.size()){puts("rom");return 1;}fclose(f);
	for(size_t i=0;i<rom.size();i++){t->rom_a=i;t->rom_d=rom[i];t->rom_wr=1;tick();}
	t->rom_wr=0;for(int i=0;i<64;i++)tick();t->reset=num("hold",0);
	FILE*fl=fopen((out+".lst").c_str(),"wb"),*fe=fopen((out+".ev").c_str(),"w"),*fn=num("lines",0)?fopen((out+".lin").c_str(),"w"):0,*fw=0;
	int pic=num("pic",0),wav=num("wav",0);unsigned wn=0;if(wav){fw=fopen((out+".wav").c_str(),"wb");char z[44]={0};fwrite(z,1,44,fw);}
	vector<unsigned char> im(512*240*3);int px=0,py=0,pn=0;bool vb=false,hb=false,hs=false,vs=false;
	int ztr=o.count("ztr")?atoi(o["ztr"].c_str()):0;long long c=0,cf=0,hc=0,vc=0,hl=0,vl=0,rs=0;int n=-1,rate=0,dial=0;size_t si=0,ci=0;double wa=0;int maxq=0;
	bool pw=false,pa=false,pwd=false,pr=false;long long busy=0;
	long long bus=num("bus",0);double maxsec=32e6*(o.count("sec")?atof(o["sec"].c_str()):2000.0),minsec=min(maxsec,96e6);
	int prob=num("pause",0),left=0;long long np=0,tot=0;unsigned rs1=12345;auto rnd=[&](){rs1^=rs1<<13;rs1^=rs1>>17;rs1^=rs1<<5;return rs1;};
	int rp=num("rpos",0),rpn=0;long long hl0=0,vl0c=0,rpt=0,bad=0,hsn=0,vsn=0,steady=0,moved=0;long long hr=0,vr=0,hmn=1e9,hmx=0,vmn=1e9,vmx=0,lm=1e9,lx1=0,pm=1e9,px1=0;bool h1=false,v1=false,ce1=false;unsigned long long s1=0;
	int adj=num("adj",0),as=-1,ap=0;long long lx=0;int hw=0,vw=0,hmin=9999,hmax=0,vmin=9999,vmax=0,smin=99999,smax=0,lmin=99999,lmax=0,hc0=0,vl0=0;
	while(n<frames && c<(n<0&&!t->reset?minsec:maxsec)){
		// inputs change at the start of the game's pictures, coins at a time after one
		if(ci<co.size()&&n==co[ci].f&&(c-cf)>=co[ci].dt*32e6){t->coin=co[ci].m;ci++;}
		if(prob){ // random pauses, 1 clock to 0.1 s long; c counts the clocks of the game only
			if(!left&&(int)(rnd()%prob)==0){left=(rnd()&3)?1+rnd()%200:1+rnd()%3200000;np++;t->pause=1;}
			while(left){left--;tick();tot++;if(!left)t->pause=0;}
		}
		tick();c++;
		if(c<bus){static int oa=-1;int ea=P(eab)<<1;if(ea!=oa)fprintf(fe,"%lld %06x\n",c,ea);oa=ea;}
		bool st=P(ref_start);
		if(st){
			n++;fprintf(fe,"F %d %.6f run=%d\n",n,c/32e6,(int)P(ref_run));cf=c;
			unsigned short b[10240];int k=0;for(;k<10240;k++){b[k]=(P(ram_h__DOT__mem)[k]<<8)|P(ram_l__DOT__mem)[k];if(k>17&&!(b[k]&0xf000)){k++;break;}}
			int hd[2]={n,k};fwrite(hd,4,2,fl);fwrite(b,2,k,fl);
			while(si<sc.size()&&sc[si].f<=n){t->btn=sc[si].btn;rate=sc[si].rate;t->test=sc[si].test;si++;}
			dial=(dial+rate)&255;t->dial=dial;
		}
		if(pr&&!P(ref_run))fprintf(fe,"R %d %.3f\n",n,(c-cf)/32e3);pr=P(ref_run);
		if(P(aud_wr))fprintf(fe,"C %d %d %02x\n",n,(P(eab)>>0)&15,P(cpu_do)>>8);
		if(P(sound__DOT__sel_wr)){int a=P(sound__DOT__a);fprintf(fe,"Z %d %02x %02x\n",n,a&0x61,P(sound__DOT__dout));}
		if(ztr){static int ring[4096],ri=0,om=1;int m=P(sound__DOT__m1_n)|P(sound__DOT__mreq_n);if(!m&&om){int pc=P(sound__DOT__a);ring[ri++&4095]=pc|(P(sound__DOT__int_req)<<16)|(P(sound__DOT__cmd_full)<<17);
			if(pc==0&&ri>1){fprintf(fe,"ZRESET %.6f",c/32e6);for(int i=ztr;i>0;i--)fprintf(fe," %05x",ring[(ri-i)&4095]);fprintf(fe,"\n");}}om=m;}
		if(P(wdog)&&!pwd){fprintf(fe,"WDOG %d\n",n);}pwd=P(wdog);
#ifndef NOPIC
		int q=(Q(wp)-Q(rp))&8191;if(q>maxq)maxq=q;
		if(fn){
			auto sg=[](int v){return v&0x800?v-4096:v;};
			if(Q(l_start))fprintf(fn,"%d %d ",sg(Q(x)),sg(Q(y)));
			if(Q(l_end))fprintf(fn,"%d %d %03x\n",sg(Q(x)),sg(Q(y)),Q(col));
			if(Q(f_end))fprintf(fn,"E\n");
		}
#endif
		if(fw){wa+=48000;if(wa>=32e6){wa-=32e6;short s=t->audio;fwrite(&s,2,1,fw);wn++;}}
#ifndef NOPIC
		{ // what the scaler reads at the clock with ce_pix, and one clock later
			unsigned long long s=((unsigned long long)t->rgb<<4)|(t->hsync<<3)|(t->vsync<<2)|(t->hblank<<1)|t->vblank;
			if(ce1){if(s==s1)steady++;else moved++;}ce1=t->ce_pix;s1=s;
		}
		if(rp){ // random position changes at any clock; every sync pulse in clocks
			if(rpn<rp&&c>=rpt){int v=rnd();if(v&1)t->h_adj=(v>>4)&15;if(v&2||!(v&1))t->v_adj=(v>>8)&15;rpn++;rpt=c+rnd()%(v&12?800000:3000);}
			if(t->hsync&&!h1){if(hr){lm=min(lm,c-hr);lx1=max(lx1,c-hr);}hr=c;}if(!t->hsync&&h1&&hr){hsn++;hmn=min(hmn,c-hr);hmx=max(hmx,c-hr);}
			if(t->vsync&&!v1){if(vr){pm=min(pm,c-vr);px1=max(px1,c-vr);}vr=c;}if(!t->vsync&&v1&&vr){vsn++;vmn=min(vmn,c-vr);vmx=max(vmx,c-vr);}
			h1=t->hsync;v1=t->vsync;if(rpn>=rp&&c>rpt+3200000)break;
		}
		if(t->ce_pix&&adj){ // every picture position in turn, twenty pictures each: length of every sync pulse and of every line and picture
			bool h=t->hsync,v=t->vsync;hc0++;
			if(h)hw++;
			if(!h&&hs){hmin=min(hmin,hw);hmax=max(hmax,hw);hw=0;}
			if(h&&!hs){smin=min(smin,hc0);smax=max(smax,hc0);hc0=0;if(!v&&vs){vmin=min(vmin,vw);vmax=max(vmax,vw);vw=0;}vl0++;if(v)vw++;if(v&&!vs){lmin=min(lmin,vl0);lmax=max(lmax,vl0);vl0=0;
				if(++ap%20==0||as<0){if(as>=0&&as<32)printf("%c %3d: line sync %d-%d dots, lines %d-%d dots, picture sync %d-%d lines, pictures %d-%d lines\n",as<16?'H':'V',as<16?(as^8)-8:((as-16)^8)-8,hmin,hmax,smin,smax,vmin,vmax,lmin,lmax);
					as++;if(as<16){t->h_adj=as;t->v_adj=0;}else{t->h_adj=0;t->v_adj=as-16;}if(as==32)break;
					hmin=vmin=smin=lmin=99999;hmax=vmax=smax=lmax=0;}}}
		}
		if(t->ce_pix){
			if(t->hsync&&!hs){hl=c-hc;hc=c;}hs=t->hsync;
			if(t->vsync&&!vs){vl=c-vc;vc=c;}vs=t->vsync;
			if(pic&&!t->hblank&&!t->vblank&&px<512&&py<240){int a=(py*512+px)*3;im[a]=t->rgb>>16;im[a+1]=t->rgb>>8;im[a+2]=t->rgb;}
			if(!t->hblank)px++; if(t->hblank&&!hb){px=0;if(!t->vblank)py++;}hb=t->hblank;
			if(t->vblank&&!vb){pn++;if(pic&&pn%pic==0){char z[300];snprintf(z,300,"%s_%05d.ppm",out.c_str(),n);FILE*g=fopen(z,"wb");fprintf(g,"P6 512 240 255\n");fwrite(im.data(),1,im.size(),g);fclose(g);}}
			if(!t->vblank&&vb)py=0;vb=t->vblank;
		}
#endif
	}
	if(fw){fseek(fw,0,0);unsigned h[11]={0x46464952,36+wn*2,0x45564157,0x20746d66,16,0x00010001,48000,96000,0x00100002,0x61746164,wn*2};fwrite(h,4,11,fw);fclose(fw);}
	{FILE*f=fopen((out+".ram").c_str(),"wb");for(int k=0;k<10240;k++){fputc(P(ram_h__DOT__mem)[k],f);fputc(P(ram_l__DOT__mem)[k],f);}fclose(f);}
	fclose(fl);fclose(fe);if(fn)fclose(fn);
	if(prob)printf("%lld pauses, %.1f s\n",np,tot/32e6);
	if(steady)printf("dots read with ce_pix: %lld steady, %lld changed\n",steady,moved);
	if(rp)printf("%d position changes, %.1f s: %lld line syncs of %.1f to %.1f dots, %lld picture syncs of %.4f to %.4f lines, lines %.1f to %.1f dots, pictures %.2f to %.2f lines\n",rpn,c/32e6,hsn,hmn/3.,hmx/3.,vsn,vmn/2076.,vmx/2076.,lm/3.,lx1/3.,pm/2076.,px1/2076.);
	printf("frames %d time %.3f line %.3f kHz picture %.4f Hz fifo max %d\n",n,c/32e6,hl?32e3/hl:0,vl?32e6/vl:0,maxq);
}
