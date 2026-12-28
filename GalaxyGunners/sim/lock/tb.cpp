// tb name [script|-] [dsw1 dsw2]: the 8088 runs the game program; each NMI comes after the same number of memory
// accesses as in MAME, then the memory must be equal to MAME's, frame by frame (without the stack below the pointer).
#include "Vcpu8088.h"
#include "Vcpu8088___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <string>
#include <map>
typedef unsigned char u8; typedef std::string S;
static u8 mem[1<<20];
static void load(S p,int a){ FILE*f=fopen(p.c_str(),"rb"); if(!f){printf("no %s\n",p.c_str());exit(1);} fread(mem+a,1,65536,f); fclose(f); }
#define P(x) top->rootp->cpu8088__DOT__##x
int main(int c,char**v){ setvbuf(stdout,0,_IOLBF,0);
	S d="/w/out/"+S(v[1])+"/m"; S rd=getenv("ROMS")?getenv("ROMS"):"/w/roms/";
	load(rd+"gg03.bin",0x10000); load(rd+"gg02.bin",0x20000); load(rd+"gg01.bin",0x70000); load(rd+"gg01.bin",0xf0000);
	struct N{long cnt;int f;}; std::vector<N> nm; std::vector<int> reg; std::map<int,std::vector<std::pair<S,int>>> scr;
	char s[200]; int lf=-1; FILE*f=fopen((d+".log").c_str(),"r"); long tt; int a,b; char w[20];
	while(fgets(s,200,f)){ if(sscanf(s,"%ld %19s",&tt,w)!=2)continue; char*r=strstr(s,w)+strlen(w);
		if(!strcmp(w,"frame")) lf=atoi(r); else if(!strcmp(w,"nmi")) nm.push_back({atol(r),lf}); else if(!strcmp(w,"reg")){ sscanf(r,"%x %x",&a,&b); reg.push_back((a&3)<<8|b);} }
	if(c>2&&v[2][0]!='-'){ f=fopen((S("/w/sim/play/")+v[2]).c_str(),"r"); int fr; char p[20],x[20]; while(fgets(s,200,f)) if(sscanf(s,"%d %19s %19s",&fr,p,x)==3) scr[fr].push_back({p,(int)strtol(x,0,0)}); }
	std::map<S,int> in={{"p1",0xff},{"p2",0xff},{"dsw1",c>3?(int)strtol(v[3],0,0):0xff},{"dsw2",c>4?(int)strtol(v[4],0,0):0xf9}};
	FILE*fr=fopen((d+".ram").c_str(),"rb"); const long RS=0x1aa00; std::vector<u8> ram(RS);
	Vcpu8088*top=new Vcpu8088; top->ce=1; top->intr=0; top->nmi=0; long t=0,cnt=0; size_t k=0,rk=0; int stkf=0,good=0,badf=0,off=0,rbad=0; int hold=0; int last_f=-1; bool vec=false;
	long ntr=getenv("TRACE")?atol(getenv("TRACE")):0; int tb=0; FILE*tf=ntr?fopen((d+".acc").c_str(),"r"):0;
	auto apply=[&](int upto){ for(int x=last_f+1;x<=upto;x++) for(auto&q:scr[x]) in[q.first]=q.second; last_f=upto; };
	auto ramhit=[&](unsigned a){ return a<0x8000||(a>=0x52000&&a<0x58000)||(a>=0x60000&&a<0x70000); };
	while(k<nm.size()&&t<4000000000L){
		top->reset_n=t>8; unsigned ad=top->addr;
		u8 q=0; if(ad<0x8000||(ad>=0x52000&&ad<0x52200)||(ad>=0x54000&&ad<0x56800)||(ad>=0x60000&&ad<0x70000)||(ad>=0x10000&&ad<0x30000)||(ad>=0x70000&&ad<0x80000)||ad>=0xf0000) q=mem[ad];
		if(ad>>2==0x14c00) q=in[ad==0x53000?"p1":ad==0x53001?"p2":ad==0x53002?"dsw1":"dsw2"];
		top->din=q; top->clk=0; top->eval();
		if(top->t1&&P(b_eu)&&!P(b_io)&&!P(b_inta)&&ramhit(ad)){
			if(ad==8&&!P(b_wr)){ vec=true;
				int fi=nm[k].f; if(cnt!=nm[k].cnt){ if(off<5) printf("frame %d: NMI after %ld accesses, MAME %ld\n",fi,cnt,nm[k].cnt); off++; cnt=nm[k].cnt; }
				fseek(fr,fi*RS,0); if(fread(ram.data(),1,RS,fr)!=(size_t)RS) break;
				bool stk=false; unsigned sp=P(SS)*16+P(SP); int bad=0; unsigned fa=0; auto cmp=[&](unsigned m,long o,unsigned n){ for(unsigned i=0;i<n;i++) if(mem[m+i]!=ram[o+i]){ if(m+i>=0x7e00&&m+i<0x8000){ if(m+i>=sp) stk=true; continue; } if(!bad)fa=m+i; bad++; } };
				cmp(0,0,0x8000); cmp(0x52000,0x8000,0x200); cmp(0x54000,0x8200,0x2800); cmp(0x60000,0xaa00,0x10000);
				if(bad){ if(badf<6) printf("frame %d: %d bytes differ, first %05x: %02x, MAME %02x (sp %05x)\n",fi,bad,fa,mem[fa],ram[fa<0x8000?fa:fa<0x53000?fa-0x52000+0x8000:fa<0x60000?fa-0x54000+0x8200:fa-0x60000+0xaa00],sp); badf++; if(badf>30) break; } else good++; if(stk) stkf++;
				k++; }
			if(tf&&cnt<ntr){ char e[30]; if(!P(b_wr)) sprintf(e,"r %05x %02x",ad,q); else sprintf(e,"w %05x %02x",ad,(P(eu_data)>>(P(addr_hi)?8:0))&255); if(!fgets(s,200,tf)||strncmp(s,e,10)){ printf("access %ld: %s, MAME %s (cs %x ip %x)\n",cnt,e,s,P(CS),P(IP)); if(++tb>6) return 1; } }
			cnt++;
			if(k<nm.size()&&cnt==nm[k].cnt){ hold=3; apply(nm[k].f+1); }
		}
		if(top->wr&&!top->io){ u8 o=top->dout; mem[ad]=o; if(ad>>2==0x14c00&&(ad&1)==0){ int e=(ad&3)<<8|o; if(rk<reg.size()&&reg[rk]!=e){ if(rbad++<3) printf("register write %zu: %x, MAME %x\n",rk,e,reg[rk]); } rk++; } }
		top->nmi=hold>0; if(hold)hold--;
		top->clk=1; top->eval(); t++;
	}
	auto W=[&](int a){ return mem[a]|mem[a+1]<<8; }; if(getenv("VARS")) printf("dsw1 %02x: copy %02x, %d credits for %d coins, difficulty %d, demo sounds %d, continue %d, service %d; more:",in["dsw1"],W(0x4b8c),W(0x45b2),W(0x282c),W(0x45ba),W(0x4586),W(0x4c1a),W(0x2874)); if(getenv("VARS")){ char b[200]; strcpy(b,getenv("VARS")); for(char*q=strtok(b,",");q;q=strtok(0,",")){ int a=strtol(q,0,16); printf(" [%x]=%d",a,W(a)); } printf("\n"); }
	printf("%s: %zu NMIs, %d with equal memory (%d of them with other leftovers on the stack), %d not, %d at another access count; %zu register writes, %d wrong; %.1f MHz average\n",v[1],k,good,stkf,badf,off,rk,rbad,t/(nm.empty()?1:(double)(nm.back().f+1)/60)/1e6);
}
