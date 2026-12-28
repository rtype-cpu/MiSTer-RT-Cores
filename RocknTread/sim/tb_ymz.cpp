// rtl/ymz280b.sv against a sample by sample model of the chip as MAME documents it.
//   tb_ymz <seed> [ticks]      or      tb_ymz log <ymz.txt> <snd.bin> <out.s16> <first 0|1>
// The log is cap.lua's; its register 2 is the sample bank, mapped as rtl/board.sv does it (first: Rock'n Tread 1).
#include "Vymz280b.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
using namespace std;
static vector<uint8_t> rom(1<<24);
struct V{int fnum=0,mode=0,lvl=0,pan=0,loop=0,kon=0,play=0,tail=0;uint32_t st=0,ls=0,le=0,en=0,pos=0;int sig=0,step=127,lsig=0,lstep=127,lc=0,frac=512,prv=0,cur=0;};
struct M{V v[8];int sel=0,status=0,ke=0;
 void w(int a,int d){if(!a){sel=d;return;} if(sel>=0x80){if(sel==0xff){int k=d>>7;if(ke&&!k)for(auto&x:v)x.play=x.tail=0;if(!ke&&k)for(auto&x:v)if(x.kon&&x.loop)x.play=1;ke=k;}return;}
  V&x=v[sel>>2&7];auto h=[&](uint32_t&r,int s){r=(r&~(255u<<s))|d<<s;};int s=16-8*((sel>>5)-1);
  if(sel<0x20)switch(sel&3){case 0:x.fnum=(x.fnum&256)|d;break;case 1:{x.fnum=(x.fnum&255)|(d&1)<<8;x.loop=d>>4&1;int m=d>>5&3;if(!m)d&=127;else x.mode=m;if(!x.kon&&(d&128)&&ke){x.play=1;x.pos=x.st*2;x.sig=x.lsig=0;x.step=x.lstep=127;x.lc=0;x.tail=0;}else if(x.kon&&!(d&128))x.play=x.tail=0;x.kon=d>>7;break;}case 2:x.lvl=d;break;case 3:x.pan=d&15;}
  else switch(sel&3){case 0:h(x.st,s);break;case 1:h(x.ls,s);break;case 2:h(x.le,s);break;case 3:h(x.en,s);}}
 static int clip(int x){return x>32767?32767:x<-32768?-32768:x;}
 int gen(V&x,int n){static const int sc[8]={0xe6,0xe6,0xe6,0xe6,0x133,0x199,0x200,0x266};int o;uint32_t a=x.pos/2;
  if(x.mode==1){int k=rom[a&0xffffff]>>((~x.pos&1)<<2);int d=(k&7)*2+1;if(k&8)d=-d;x.sig=clip(x.sig+x.step*d/8);x.step=x.step*sc[k&7]>>8;if(x.step>0x6000)x.step=0x6000;if(x.step<127)x.step=127;o=x.sig;x.pos++;
   if(x.loop){if(x.pos==x.ls*2&&!x.lc){x.lsig=x.sig;x.lstep=x.step;}if(x.pos>=x.le*2&&x.kon){x.pos=x.ls*2;x.sig=x.lsig;x.step=x.lstep;x.lc=1;}}}
  else{o=x.mode==2?(int8_t)rom[a]*256:(int16_t)(rom[a]|rom[(a+1)&0xffffff]<<8);x.pos+=x.mode==2?2:4;if(x.loop&&x.pos>=x.le*2&&x.kon)x.pos=x.ls*2;}
  if(x.pos>=x.en*2){x.play=0;x.tail=1;status|=1<<n;}return o;}
 void tick(int&L,int&R){int l=0,r=0;for(int n=0;n<8;n++){V&x=v[n];if(!x.play&&!x.tail&&!x.cur&&!x.prv){x.frac=512;continue;}
  if(x.frac>=512){x.frac-=512;x.prv=x.cur;if(x.play)x.cur=gen(x,n);else if(x.tail&&x.cur){int t=x.cur;x.cur=t<0?-((-t*15)>>4):(t*15)>>4;}else x.cur=x.tail=0;}
  int s=((long)x.prv*(512-x.frac)+(long)x.cur*x.frac)>>9;int vl=x.pan<=8?x.lvl:x.lvl*(15-x.pan)/7,vr=x.pan>=8?x.lvl:x.pan?x.lvl*(x.pan-1)/7:0;l+=(s*vl)>>1;r+=(s*vr)>>1;x.frac+=(x.mode==1?x.fnum&255:x.fnum)+1;}
  L=clip(l>>8);R=clip(r>>8);}
};
int main(int c,char**v){bool lg=!strcmp(v[1],"log");srand(lg?0:atoi(v[1]));int N=c>2&&!lg?atoi(v[2]):20000;for(auto&x:rom)x=rand()>>7;
 struct E{double t;int a,d;};vector<E>ev;FILE*of=0;
 if(lg){FILE*f=fopen(v[3],"rb");rom.resize(1<<27);size_t n=fread(rom.data(),1,rom.size(),f);fclose(f);rom.resize(n);f=fopen(v[2],"r");E e;while(fscanf(f,"%lf %d %x",&e.t,&e.a,&e.d)==3)ev.push_back(e);fclose(f);of=fopen(v[4],"wb");N=int((ev.back().t+1)*88200);}
 M m;auto*t=new Vymz280b;long k=0;int lat=20,bank=0;bool fi=lg&&c>5&&atoi(v[5]);
 auto map=[&](uint32_t w)->size_t{if(!lg)return w;int hi=w>>19&3,bk=fi?bank>>2&7:bank>>2&15,b=bk*3+hi;if(!fi){if(bk==7)b=1;else if(bk==8)b=hi==1?1:hi==2?6:15;else if(bk>8)b=hi;}if(!hi)b=0;return (size_t)b<<19|(w&0x7ffff);};
 auto rb=[&](size_t i)->uint8_t{return i<rom.size()?rom[i]:0xff;};int ok=0,bad=0,first=-1,cnt=0;int wait=0;size_t ei=0;
 auto step=[&]{bool rq=t->mem_req;uint32_t a=t->mem_addr;t->clk=0;t->eval();t->clk=1;t->eval();t->mem_ok=0;if(rq&&!t->mem_ok){if(++cnt>=lat){uint64_t x=0;for(int i=7;i>=0;i--)x=x<<8|rb(map(a)*8+i);t->mem_data=x;t->mem_ok=1;cnt=0;}}else cnt=0;k++;};
 auto wr=[&](int r,int d){d&=255;t->cs=1;t->we=1;t->a0=0;t->din=r;step();m.w(0,r);t->a0=1;t->din=d;step();m.w(1,d);t->cs=0;t->we=0;};
 t->reset=1;for(int i=0;i<5;i++)step();t->reset=0;
 // the output tick is found from the accumulator: count 88200/48e6 as the core does
 long acc=0;int L=0,R=0;bool pend=0;
 for(int i=0;i<5;i++)acc=0; 
 if(lg){long s=0;double T=0;while(ei<ev.size()||s<N*544L){T=s/48e6;if(ei<ev.size()&&T>=ev[ei].t&&ev[ei].a==2)bank=ev[ei++].d;else if(ei<ev.size()&&T>=ev[ei].t){t->cs=1;t->we=1;t->a0=ev[ei].a;t->din=ev[ei].d;ei++;}step();t->cs=0;t->we=0;step();s+=2;if(s%1000<2){int16_t o[2]={(int16_t)t->left,(int16_t)t->right};fwrite(o,2,2,of);}}
  fclose(of);printf("log done %.2f s, 48 kHz stereo\n",s/48e6);return 0;}
 wr(0xff,0x80);int len=0;(void)pend;
 for(int q=0;q<N;q++){ // wait for a quiet moment right after a tick has been worked
  // run one tick period, sampling the output just before the next tick
  if(q%50==0){int n=rand()%8;int md=1+rand()%3;uint32_t s=rand()&0xffff,l=8+rand()%200;s&=~1;l&=~1;uint32_t lp=s+(rand()%l&~1);wr(n*4+1,0);
   uint32_t A[4]={s,lp,s+l-(rand()%2?0:(l>8?4:0)),s+l};if(A[2]<=A[1])A[2]=A[1]+2,A[3]=A[2]+rand()%8*2;for(int j=0;j<4;j++)for(int b=0;b<3;b++)wr(0x20*(b+1)+n*4+j,A[j]>>(16-8*b)&255);
   wr(n*4,rand());wr(n*4+2,rand());wr(n*4+3,rand()&15);wr(n*4+1,0x80|md<<5|(rand()&1)<<4|(rand()&1));len++;}
  if(q%333==17)wr((rand()%8)*4+1,0);
  // advance to the next tick: the chip publishes left/right together; watch st via period
  long goal=(long)((q+1)*48000000.0/88200)+400; while(k<goal)step();
  m.tick(L,R);if((int16_t)t->left==L&&(int16_t)t->right==R)ok++;else{bad++;if(first<0){first=q;printf("at %d: got %d %d want %d %d\n",q,(int16_t)t->left,(int16_t)t->right,L,R);}}
 }
 // status
 t->cs=1;t->we=0;t->a0=1;step();t->cs=0;printf("seed %s: %d equal, %d differ, %d notes, status %02x model %02x\n",v[1],ok,bad,len,t->dout,m.status);return bad!=0||t->dout!=m.status;}
