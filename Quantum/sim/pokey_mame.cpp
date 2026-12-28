// The sound chip alone beside the rules of MAME's: every write of a run, every channel at every clock.
// pokey_mame <writes.txt> <out.raw>
#include "Vpokey.h"
#include "Vpokey___024root.h"
#include <cstdio>
#include <cstdint>
#include <cstring>
struct model{ // written after MAME's documented behaviour, one step a clock
	int p4=0,p5=0,p9=0,p17=0,c28=0,c114=0,ctl=0,sk=0,F[4]={},C[4]={0xb0,0xb0,0xb0,0xb0},cnt[4]={},bor[4]={},o[4]={},fs[4]={};
	static int t4[15],t5[31],t9[511],t17[131071];
	static void init(){ int l=0; for(int i=0;i<15;i++){ l=(l<<1)|(~((l>>2)^(l>>3))&1); t4[i]=l&15; } l=0; for(int i=0;i<31;i++){ l=(l<<1)|(~((l>>2)^(l>>4))&1); t5[i]=l&31; }
		l=511; for(int i=0;i<511;i++){ int in=(l^(l>>5))&1; l=(l>>1)|(in<<8); t9[i]=l; } l=131071; for(int i=0;i<131071;i++){ int in8=((l>>8)^(l>>13))&1,in=l&1; l>>=1; l=(l&0xff7f)|(in8<<7); l|=in<<16; t17[i]=l; } }
	void rc(int i){ cnt[i]=F[i]^255; bor[i]=0; }
	void inc(int i,int n){ cnt[i]=(cnt[i]+1)&255; if(!cnt[i]&&!bor[i]) bor[i]=n; }
	bool chk(int i){ return bor[i]>0&&--bor[i]==0; }
	void pro(int i){ if((C[i]&128)||(t5[p5]&1)) o[i]=(C[i]&32)?o[i]^1:(C[i]&64)?t4[p4]&1:(ctl&128)?t9[p9]&1:t17[p17]&1; }
	void step(){
		if(sk&3){ p4=(p4+1)%15; p5=(p5+1)%31; p9=(p9+1)%511; p17=(p17+1)%131071; bool a=++c28>=28,b=++c114>=114; if(a)c28=0; if(b)c114=0; bool t=(ctl&1)?b:a;
			if(ctl&64) inc(0,(ctl&16)?7:4); else if(t) inc(0,1); if(ctl&32) inc(2,(ctl&8)?7:4); else if(t) inc(2,1); if(t){ if(!(ctl&16)) inc(1,1); if(!(ctl&8)) inc(3,1); } }
		if(chk(2)){ if(ctl&8) inc(3,1); else rc(2); pro(2); fs[0]=(ctl&4)?o[0]:1; }
		if(chk(3)){ if(ctl&8) rc(2); rc(3); pro(3); fs[1]=(ctl&2)?o[1]:1; }
		if((sk&8)&&bor[1]==1) rc(0);
		if(chk(0)){ if(ctl&16) inc(1,1); else rc(0); pro(0); }
		if(chk(1)){ if(ctl&16) rc(0); rc(1); pro(1); }
	}
	void write(int r,int d){ if(r<8){ if(r&1)C[r>>1]=d; else F[r>>1]=d; } else if(r==8)ctl=d; else if(r==9){ for(int i=0;i<4;i++){ rc(i); o[i]=0; fs[i]=i<2; } } else if(r==15){ sk=d; if(!(d&3)) p4=p5=p9=p17=c28=c114=0; } }
	int on(int i){ return o[i]^fs[i]; }
};
int model::t4[15],model::t5[31],model::t9[511],model::t17[131071];
int main(int c,char**v){
	model::init(); static model m[2]; Vpokey*t[2]; for(auto&p:t){ p=new Vpokey; p->clk=0;p->ce=1;p->reset=1;p->cs=p->we=0;p->pot=0;p->eval(); for(int i=0;i<4;i++){p->clk=1;p->eval();p->clk=0;p->eval();} p->reset=0; }
	FILE*f=fopen(v[1],"r"); long k; int r,d; long bad[2][4]={},n=0; bool more=fscanf(f,"%ld %d %d",&k,&r,&d)==3; int shown=0;
	for(;n<36000000;n++){
		bool w=more&&k==n; int q=w?r>>4:0;
		for(int i=0;i<2;i++){ t[i]->cs=t[i]->we=(w&&q==i); t[i]->addr=r&15; t[i]->din=d; t[i]->clk=1; t[i]->eval(); t[i]->clk=0; t[i]->eval(); m[i].step(); }
		if(w){ m[q].write(r&15,d); more=fscanf(f,"%ld %d %d",&k,&r,&d)==3; }
		for(int i=0;i<2;i++){ auto*R=t[i]->rootp; for(int j=0;j<4;j++){ int o=((R->pokey__DOT__out>>j)&1)^(j<2?(R->pokey__DOT__hold>>j)&1:0); if(o!=m[i].on(j)){ bad[i][j]++; if(shown++<20) printf("clock %ld chip %d channel %d: core %d model %d\n",n,i,j,o,m[i].on(j)); } } }
	}
	printf("%ld clocks; different: %ld %ld %ld %ld, %ld %ld %ld %ld\n",n,bad[0][0],bad[0][1],bad[0][2],bad[0][3],bad[1][0],bad[1][1],bad[1][2],bad[1][3]);
}
