// tb out frames [script|-] [dsw1 dsw2]: the whole core runs freely. Writes pictures (every SNAP-th), the YM2151 writes, sound at 48 kHz and a log.
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <string>
#include <map>
#include <algorithm>
typedef unsigned char u8; typedef std::string S;
#define G(x) top->rootp->top__DOT__g__DOT__##x
int main(int c,char**v){ setvbuf(stdout,0,_IOLBF,0);
	Vtop*top=new Vtop; S d=S("/w/out/")+v[1]; int frames=atoi(v[2]); int snap=getenv("SNAP")?atoi(getenv("SNAP")):10; bool fast=!getenv("SLOWLOAD");
	std::map<int,std::vector<std::pair<S,int>>> scr; char s[200];
	if(c>3&&v[3][0]!='-'){ FILE*f=fopen((S("/w/sim/play/")+v[3]).c_str(),"r"); int fr; char p[20],x[20]; while(fgets(s,200,f)) if(sscanf(s,"%d %19s %19s",&fr,p,x)==3) scr[fr].push_back({p,(int)strtol(x,0,0)}); }
	top->p1=top->p2=0xff; top->dsw1=c>4?strtol(v[4],0,0):0xff; top->dsw2=c>5?strtol(v[5],0,0):0xf9; top->flip=getenv("FLIP")!=0; top->long_frame=getenv("LONG")!=0; top->pause=0; top->ioctl_wr=0;
	long t=0; auto clk=[&]{ top->clk=1; top->eval(); top->clk=0; top->eval(); t++; };
	top->reset=1; while(!top->ready) clk();
	std::vector<S> list={"03","02","01","20"}; for(int i=0;i<9;i++) for(int b:{54,38,22}) list.push_back(std::to_string(b+i));
	std::vector<u8> rom; for(auto&n:list){ FILE*f=fopen(("/w/roms/gg"+n+".bin").c_str(),"rb"); if(!f){printf("no gg%s\n",n.c_str());return 1;} size_t o=rom.size(); rom.resize(o+65536); fread(&rom[o],1,65536,f); fclose(f); }
	if(getenv("HACK")) for(auto&q:{std::make_pair(1,"2_eo_a"),std::make_pair(-1,"16_cj3_b")}){ int k=q.first; if(k<0) for(size_t i=0;i<list.size();i++) if(list[i]=="41") k=i; FILE*f=fopen((S("/w/roms/galaxygnh/")+q.second+".bin").c_str(),"rb"); if(!f){printf("no hack ROM\n");return 1;} fread(&rom[k*65536],1,65536,f); fclose(f); }
	// PAUSE=seed: pauses of random length at random moments. The script then counts frame interrupts, not pictures. HASH=1: checksum of the main memory at each interrupt
	unsigned cseed=getenv("COINS")?atoi(getenv("COINS")):0; long cnext=48000000L*3; int ccnt=0; bool cdown=false; std::vector<std::vector<int>> csnap;
	bool edge=getenv("EDGE")!=0,ce_seen=false,lv=false,ehb=true,evb=true,evd=false; int lr=0,lsz=0,vdl=0; long echg=0,ebad=0,en=0,eeq=0; std::vector<int> e0,e1;
	unsigned seed=getenv("PAUSE")?atoi(getenv("PAUSE")):0; bool keyn=getenv("HASH")!=0; long pnext=seed?48000000L*2:-1; int npause=0; long ptot=0; auto rnd=[&]{ seed=seed*1103515245u+12345u; return (seed>>8)&0xffffff; };
	// MAME=name: at each frame interrupt the memory is compared with the recording. FORCE=a-b,..: these bytes are then taken from it
	FILE*mr=0; std::vector<int> mf; const long RS=0x1aa00; std::vector<u8> ram(RS); std::vector<std::pair<int,int>> force; bool ign=getenv("IGN")!=0; int scrn=0,sync=getenv("SYNC")?atoi(getenv("SYNC")):1<<30,cand=99,cnt=0,nsync=0; int run=0,tol=getenv("TOL")?atoi(getenv("TOL")):0; int align=getenv("ALIGN")?atoi(getenv("ALIGN")):100,shift=0; long forced=0; std::vector<int> mv; int peq=0,pne=0,pshown=0; std::vector<u8> pens,mpic(352*256*4); FILE*mp=0; int hist[8]={0},lag=getenv("LAG")?atoi(getenv("LAG")):4; int seq=0,sne=0; long palbad=0,recbad=0; int meq=0,mne=0,shown=0; std::map<int,int> where;
	if(getenv("MAME")){ keyn=true; S md=S("/w/out/")+getenv("MAME")+"/m"; mr=fopen((md+".ram").c_str(),"rb"); mp=fopen((md+".raw").c_str(),"rb"); FILE*ml=fopen((md+".log").c_str(),"r"); long tt; char w[20]; int lf=-1; if(!mr||!ml){printf("no recording\n");return 1;}
		while(fgets(s,200,ml)) if(sscanf(s,"%ld %19s",&tt,w)==2){ if(!strcmp(w,"frame")) lf=atoi(strstr(s,"frame")+5); else if(!strcmp(w,"nmi")) mf.push_back(lf); } fclose(ml);
		if(getenv("FORCE")){ char b[300]; strcpy(b,getenv("FORCE")); for(char*q=strtok(b,",");q;q=strtok(0,",")){ int a,e; int n=sscanf(q,"%x-%x",&a,&e); force.push_back({a,n>1?e:a}); } } }
	int wbad=0;
	for(size_t a=0;a<rom.size();a++){ if(a>=0x40000&&fast&&(a>>8&255)) { // through the loader only the first page of each picture ROM, the rest directly
			int n=(a>>16)-4,k=n/3,p=n%3,o=a&65535,row=k<<14|o>>2,g=o&3,b=p<2?g*2+p:8+g; auto&w=top->rootp->top__DOT__m__DOT__mem[1<<21|(row*8+b/2)]; w=b&1?(w&0xff)|rom[a]<<8:(w&0xff00)|rom[a]; continue; }
		top->ioctl_addr=a; top->ioctl_dout=rom[a]; top->ioctl_wr=1; clk(); top->ioctl_wr=0; do clk(); while(top->ioctl_wait);
		for(int i=0;i<4;i++) clk(); }
	for(size_t a=0;a<rom.size();a++){ int n=(a>>16)-4,k=n/3,p=n%3,o=a&65535; if(a>=0x30000&&a<0x40000)continue; unsigned w; int b; if(n<0){w=a>>1;b=a&1;} else {int g=o&3; b=p<2?g*2+p:8+g; w=1<<21|((k<<14|o>>2)*8+b/2);} if((top->rootp->top__DOT__m__DOT__mem[w]>>(b&1?8:0)&255)!=rom[a]) wbad++; }
	printf("loaded, %d bytes wrong\n",wbad);
	for(int i=0;i<2000;i++) clk(); top->reset=0; t=0;
	if(getenv("RESETS")){ // RESETS=n,seed,delay,shortest: n resets of 1 to 3000 clocks at random moments, every second one while the game still starts; the SDRAM waits up to delay clocks more.
		// Every word the main processor takes is compared with the ROM; at interrupt 100 the memory must be that of the first start
		int n=0,delay=0; unsigned sd=1; int lmin=1,ll=0; sscanf(getenv("RESETS"),"%d,%u,%d,%d",&n,&sd,&delay,&lmin); auto R=[&](unsigned m){ sd=sd*1103515245u+12345u; return (sd>>8)%m; };
		std::vector<u8> ref; auto&m=G(game__DOT__ram__DOT__mem); long words=0,wrong=0,lw=0,held=0; int nm=0,no=0; long hold=0,hn=0; bool dl=false; int up=0,down=0,worst=0,fly=0,short_=0;
		auto step=[&]{ if(dl){ if(hold>0){ hold--; held++; } else if(--hn<=0){ hold=R(delay)+1; hn=R(200)+1; } } G(sdram__DOT__hold)=dl&&hold>0;
			if(!top->reset&&G(game__DOT__ce_main)&&G(game__DOT__t3)&&G(game__DOT__s_rom)&&G(game__DOT__rd)){ unsigned a=G(game__DOT__a); int o=(a>>16)==1?a-0x10000:(a>>16)==2?a-0x10000:0x20000+(a&65535); words++; if(G(game__DOT__din)!=rom[o]&&wrong++<5) printf("address %05x: %02x, ROM %02x\n",a,G(game__DOT__din),rom[o]); }
			clk(); if(G(game__DOT__nmi_cnt)==3&&no!=3) nm++; no=G(game__DOT__nmi_cnt); };
		auto start=[&](int to,long lim){ long t0=t; while(nm<to&&t-t0<lim) step(); return nm>=to; };
		auto rst=[&]{ if(!G(sdram__DOT__rom_ok)) fly++; int l=R(3)==0?R(20)+1:R(3000)+1; if(l<lmin) l+=lmin; ll=l; if(l<20) short_++; top->reset=1; for(int i=0;i<l;i++) step(); top->reset=0; nm=0; no=0; };
		start(100,48000000L*4); for(int i=0;i<0x7e00;i++) ref.push_back(m[i]); printf("first start: interrupt %d at %.2f s\n",nm,t/48e6); dl=delay>0;
		for(int k=0;k<n;k++){ long w=R(1600000); for(long i=0;i<w;i++) step(); int at=nm; if(k&1){ rst(); long q=R(80400000)+1; for(long i=0;i<q;i++) step(); at=nm; } int f0=fly; rst(); bool ok=start(100,48000000L*4); int b=0; for(int i=0;i<0x7e00;i++) b+=m[i]!=ref[i]&&i!=0x12c&&i!=0x3b9c; if(b>worst)worst=b; if(ok&&b==0) up++; else down++;
			printf("reset %d, %d clocks, at interrupt %d%s%s: %s, %d bytes differ, words %ld, wrong %ld\n",k+1,ll,at,k&1?" of a start":"",fly>f0?", word under way":"",ok?"up":"NOT UP",b,words-lw,wrong); lw=words; }
		printf("RESULT %d resets (%d while starting): %d up, %d not or different, most bytes %d; %d resets of all with a word under way, %d shorter than 20 clocks; %ld program words, %ld wrong; memory held %.1f %% of the time; sdram errors %d\n",n,n/2,up,down,worst,fly,short_,words,wrong,100.0*held/t,top->rootp->top__DOT__m__DOT__bad); return 0; }
	FILE*fp=fopen((d+".rgb").c_str(),"wb"),*fy=fopen((d+".ym").c_str(),"w"),*fa=fopen((d+".pcm").c_str(),"wb"),*fl=fopen((d+".log").c_str(),"w"),*fh=fopen((d+".hash").c_str(),"w");
	int ph=0; std::vector<u8> pic; std::vector<int> cols; long lates=0,slips=0,torn=0; int fr=0; bool vb=false,hs=false; long th=0,line=0,vt=0,frl=0; int nmis=0,nmiold=0; long peak=0;
	while(keyn?nmis<frames:fr<frames){
		// EDGE: the picture as read just before the clock edge with ce_pix (where the scaler and the scandoubler take it) and one clock after it
		if(edge&&top->ce_pix){ bool vis=!top->hblank&&!top->vblank; if(vis) e0.push_back(top->rgb); if(ce_seen&&((vis!=lv)||(vis&&top->rgb!=lr))) echg++; }
		bool cewas=top->ce_pix;
		clk(); ph=cewas?0:ph+1; // dots are read two clocks after they appear
		if(edge&&cewas){ ce_seen=true; lv=!top->hblank&&!top->vblank; lr=top->rgb; if(lv) e1.push_back(lr); if(top->hblank&&!ehb&&!top->vblank){ if((int)e1.size()-lsz!=352) ebad++; lsz=e1.size(); } ehb=top->hblank;
			if(top->vblank&&!evb){ evd=true; } evb=top->vblank; if(evd&&vdl++==2){ evd=false; vdl=0; if(e1.size()==352*256){ en++; if(e0==e1) eeq++; } e0.clear(); e1.clear(); lsz=0; } }
		// COINS=seed: coin buttons held 0.02 to 2 s at random moments
		if(cseed&&t>=cnext){ static const int ms[8]={20,30,50,100,200,500,1000,2000}; if(!cdown&&ccnt){ std::vector<int> w; auto&m=G(game__DOT__ram__DOT__mem); for(int i=0;i<0x7e00;i+=2) w.push_back(m[i]|m[i+1]<<8); csnap.push_back(w); }
			if(ccnt==16){ cseed=0; frames=0; keyn=false; } else if(!cdown){ (ccnt&1?top->p2:top->p1)=0xfe; cdown=true; cnext=t+ms[ccnt/2]*48000L; }
			else { top->p1=top->p2=0xff; cdown=false; ccnt++; cseed=cseed*1103515245u+12345u; cnext=t+(500+(cseed>>8)%300)*48000L+(cseed>>4)%800000; } }
		if(pnext>=0&&t>=pnext){ top->pause=!top->pause; long l=top->pause?rnd()%3?rnd()%2400000+1:rnd()%24000000:rnd()%96000000+1000; if(top->pause){npause++;ptot+=l;} pnext=t+l; }
		if(G(game__DOT__late_rom)) slips++; if(G(game__DOT__torn)) torn++; if(G(game__DOT__late)) lates++;
		if(G(game__DOT__ym_we)) fprintf(fy,"%ld %d %02x\n",t,G(game__DOT__sa)&1,G(game__DOT__sdout));
		if(G(game__DOT__nmi_cnt)==3&&nmiold!=3) { nmis++; if(keyn){ unsigned long h=1469598103934665603ul; auto&m=G(game__DOT__ram__DOT__mem); for(int i=0;i<0x8000;i++) h=(h^m[i])*1099511628211ul; fprintf(fh,"%d %016lx\n",nmis,h); if(mr){ // power-on takes longer than in MAME: at interrupt ALIGN the shift with the fewest different bytes is looked for
				auto rd=[&](int k){ if(k<1||k>(int)mf.size()) return false; fseek(mr,mf[k-1]*RS,0); return fread(ram.data(),1,RS,mr)==(size_t)RS; };
				// palette, sprite tables: address in the recording to the core's memory (0: not kept)
				auto tab=[&](int a)->u8*{ int i; if(a<0x8200){ i=a-0x8000; return i&1?&G(game__DOT__video__DOT__pal_h__DOT__mem)[i>>1]:&G(game__DOT__video__DOT__pal_l__DOT__mem)[i>>1]; }
					if(a<0xaa00){ i=a-0x8200; if(i<0x2000){ if((i&7)==0) return &G(game__DOT__video__DOT__list__BRA__0__KET____DOT__ram__DOT__mem)[i>>3]; if((i&7)==1) return &G(game__DOT__video__DOT__list__BRA__1__KET____DOT__ram__DOT__mem)[i>>3]; if((i&7)==2) return &G(game__DOT__video__DOT__list__BRA__2__KET____DOT__ram__DOT__mem)[i>>3]; if((i&7)==3) return &G(game__DOT__video__DOT__list__BRA__3__KET____DOT__ram__DOT__mem)[i>>3]; if((i&7)==4) return &G(game__DOT__video__DOT__list__BRA__4__KET____DOT__ram__DOT__mem)[i>>3]; return 0; } if(i<0x2400) return &G(game__DOT__video__DOT__indx__DOT__mem)[i-0x2000]; if((i&3)==0) return &G(game__DOT__video__DOT__offs__BRA__0__KET____DOT__ram__DOT__mem)[i>>2&255]; if((i&3)==1) return &G(game__DOT__video__DOT__offs__BRA__1__KET____DOT__ram__DOT__mem)[i>>2&255]; if((i&3)==2) return &G(game__DOT__video__DOT__offs__BRA__2__KET____DOT__ram__DOT__mem)[i>>2&255]; if((i&3)==3) return &G(game__DOT__video__DOT__offs__BRA__3__KET____DOT__ram__DOT__mem)[i>>2&255]; return 0; }
					i=a-0xaa00; if((i&3)==0) return &G(game__DOT__video__DOT__offs__BRA__0__KET____DOT__ram2__DOT__mem)[i>>2]; if((i&3)==1) return &G(game__DOT__video__DOT__offs__BRA__1__KET____DOT__ram2__DOT__mem)[i>>2]; if((i&3)==2) return &G(game__DOT__video__DOT__offs__BRA__2__KET____DOT__ram2__DOT__mem)[i>>2]; if((i&3)==3) return &G(game__DOT__video__DOT__offs__BRA__3__KET____DOT__ram2__DOT__mem)[i>>2]; return 0; };
				if(nmis==align){ int best=1<<30; for(int q=-6;q<=6;q++) if(rd(nmis-q)){ int b=0; for(int i=0;i<0x7e00;i++) b+=m[i]!=ram[i]; printf("shift %d: %d bytes\n",q,b); if(b<best){best=b;shift=q;} } }
				if(nmis>align&&run>=6){ // the loading of a stage waits in program loops, longer than in MAME: look for the shift again
					int best=1<<30,bq=0; for(int e=0;e<=40&&best>0;e++) for(int q:{shift+e,shift-e}) if(rd(nmis-q)){ int b=0; for(int i=0;i<0x7e00&&b<best;i++) b+=m[i]!=ram[i]; if(b<best){best=b;bq=q;} }
					if(run%50==6||best<=tol&&bq!=shift){ printf("interrupt %d: best shift %d, %d bytes:",nmis,bq,best); if(rd(nmis-bq)) for(int i=0,c=0;i<0x7e00&&c<14;i++) if(m[i]!=ram[i]){ c++; printf(" %04x:%02x/%02x",i,m[i],ram[i]); } printf("\n"); } cnt=best<=tol&&bq==cand?cnt+1:0; cand=bq;
					if(best<=tol&&(bq!=shift||nmis>=sync)&&(nmis<sync||cnt>=12)){ shift=bq; run=0; cnt=0;
						// SYNC=n: from interrupt n on, when the shift has been the same for 12 interrupts, the few bytes that still differ (counters that run from power-on) are set once
						if(nmis>=sync&&rd(nmis-shift)){ printf("interrupt %d: shift %d, set once:",nmis,shift); for(int i=0;i<0x7e00;i++) if(m[i]!=ram[i]){ printf(" %04x",i); m[i]=ram[i]; forced++; } int tc=0; for(int a=0x8000;a<RS;a++){ u8*x=tab(a); if(x&&*x!=ram[a]){ *x=ram[a]; tc++; forced++; } } printf(" and %d bytes of the tables\n",tc); nsync++; for(size_t i=mv.size()>3?mv.size()-3:0;i<mv.size();i++) mv[i]=-1; }
						else printf("interrupt %d: shift now %d, %d bytes\n",nmis,bq,best); } }
				if(nmis>=align&&rd(nmis-shift)){ for(auto&x:force) for(int a=x.first;a<=x.second;a++) if(m[a]!=ram[a]){ m[a]=ram[a]; forced++; }
				int bad=0; for(int i=0;i<0x7e00;i++) if(m[i]!=ram[i]&&!(ign&&(i==0x12c||i==0x3b9c))){ where[i]++; if(bad++<12&&shown<200) printf("%s%04x:%02x/%02x",bad==1?"interrupt ":" ",i,m[i],ram[i]); } int tc=0,ta=0; for(int a=0x8000;a<RS;a++){ u8*x=tab(a); if(x&&*x!=ram[a]){ if(!tc)ta=a; tc++; } } bad+=tc; if(bad){ if(shown++<200) printf(" (%d, %d bytes, %d of them in the tables, first %05x)\n",nmis,bad,tc,ta); mne++; run++; } else { meq++; run=0; } } else if(nmis>align) break; }
			int to=mr?mf[std::max(1,std::min(nmis-shift,(int)mf.size()))-1]+1:nmis; for(;scrn<=to;scrn++) for(auto&q:scr[scrn]) (q.first=="p1"?top->p1:top->p2)=q.second; } } nmiold=G(game__DOT__nmi_cnt);
		if(t%1000==0){ short a=top->audio; if(abs(a)>peak)peak=abs(a); fwrite(&a,2,1,fa); }
		if(top->hsync&&!hs){ line=t-th; th=t; } hs=top->hsync;
		if(mr){ for(int i=7;i>0;i--) hist[i]=hist[i-1]; hist[0]=G(game__DOT__video__DOT__pal_ra)&255; }
		if(ph==2&&mr){ if(!top->hblank&&!top->vblank){ pens.push_back(hist[lag]); cols.push_back(top->rgb); }
			if(top->vblank&&!vb){ int k=nmis-shift; mv.push_back(nmis>align&&k>=1&&k<=(int)mf.size()?mf[k-1]:-1); size_t n=mv.size(); // shown now: the tables of two blankings ago
				if(n>2&&mv[n-3]>=0&&pens.size()==352*256){ int f=mv[n-3]; static u8 p0[512],p1[512]; fseek(mr,f*RS+0x8000,0); bool ok=fread(p0,1,512,mr)==512; fseek(mr,(f+1)*RS+0x8000,0); ok&=fread(p1,1,512,mr)==512; fseek(mp,(long)(f+1)*mpic.size(),0); ok&=fread(mpic.data(),1,mpic.size(),mp)==mpic.size();
					// the recording shows picture f in the colours of f+1, so pen by pen: the core's colour is that of palette f, MAME's that of f+1
					int b=0,fx=0; for(int i=0;ok&&i<352*256;i++){ int e=top->flip?352*256-1-i:i,q=pens[i]; auto pal=[&](u8*p){ return (p[q*2]|p[q*2+1]<<8)&0x7fff; }; int mc=(mpic[e*4+2]>>3)<<10|(mpic[e*4+1]>>3)<<5|mpic[e*4]>>3; palbad+=pal(p0)!=cols[i]; recbad+=pal(p1)!=mc; if(pal(p0)!=cols[i]||pal(p1)!=mc){ if(!b)fx=i; b++; } }
					if(b&&getenv("PALT")) for(int o=-3;o<4;o++){ u8 pt[512]; fseek(mr,(f+o)*RS+0x8000,0); if(fread(pt,1,512,mr)!=512) continue; int c=0,e=-1; for(int i=0;i<352*256;i++){ int q=pens[i]; if(((pt[q*2]|pt[q*2+1]<<8)&0x7fff)!=cols[i]){ if(e<0)e=i; c++; } } printf("  palette of %d: %d differ",f+o,c); if(e>=0) printf(" pen %02x core %04x MAME %02x%02x",pens[e],cols[e],pt[pens[e]*2+1],pt[pens[e]*2]); printf("\n"); }
					if(ok){ if(nsync) { b?sne++:seq++; } if(b){ pne++; if(pshown++<30) printf("picture %d (MAME %d): %d dots differ, first %d,%d; so far colours %ld, recording %ld\n",fr,f,b,fx%352,fx/352,palbad,recbad); } else peq++; } }
				pens.clear(); cols.clear(); } }
		if(ph==2){ if(fr%snap==0&&!top->hblank&&!top->vblank){ pic.push_back((top->rgb>>10&31)<<3); pic.push_back((top->rgb>>5&31)<<3); pic.push_back((top->rgb&31)<<3); }
			if(top->vblank&&!vb){ frl=t-vt; vt=t; fprintf(fl,"%d %ld nmi %d slips %ld torn %ld late %ld\n",fr,t,nmis,slips,torn,lates); if(!pic.empty()){ if(pic.size()==352*256*3) fwrite(pic.data(),1,pic.size(),fp); pic.clear(); }
				fr++; if(!keyn) for(auto&q:scr[fr]) (q.first=="p1"?top->p1:top->p2)=q.second; }
			vb=top->vblank; }
	}
	if(mr){ printf("since the counters were set (%d times): pictures equal %d, different %d\n",nsync,seq,sne); printf("pictures equal to MAME %d, different %d; shift %d, forced bytes %ld\n",peq,pne,shift,forced); printf("memory equal to MAME at %d interrupts, different at %d; most often:",meq,mne); std::vector<std::pair<int,int>> v; for(auto&x:where) v.push_back({x.second,x.first}); std::sort(v.rbegin(),v.rend()); for(size_t i=0;i<v.size()&&i<30;i++) printf(" %04x(%d)",v[i].second,v[i].first); printf("\n"); }
	if(edge) printf("%ld pictures read just before the clock edge, %ld equal to those read after it; %ld lines without 352 dots, %ld dots changed between two edges\n",en,eeq,ebad,echg);
	if(csnap.size()){ printf("credits after each press (0.02 0.03 0.05 0.1 0.2 0.5 1 2 s, each coin 1 then coin 2):"); int best=-1,bn=-1; for(size_t i=0;i<csnap[0].size();i++){ int n=0; for(size_t k=0;k<csnap.size();k++) n+=csnap[k][i]==(int)k+1; if(n>bn){bn=n;best=i;} } for(auto&w:csnap) printf(" %d",w[best]); printf(" (address %04x, %d of %zu right)\n",best*2,bn,csnap.size()); }
	if(npause) printf("%d pauses, %.1f s in all\n",npause,ptot/48e6);
	printf("%s: %d frames, %d NMIs; line %.3f kHz, picture %.3f Hz; late program reads %ld, tables written while read %ld, late drawing %ld, sdram errors %d; sound peak %ld\n",v[1],fr,nmis,48e3/line,48e6/frl,slips,torn,lates,top->rootp->top__DOT__m__DOT__bad,peak);
}
