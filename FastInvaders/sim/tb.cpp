// tb <rom> <frames> [v8275=1] [ev=file] [snap=a,b,c-d/step] [log=file] [out=dir] [spd=n] [dip=hex] [div=clocks per dot]
// Runs the board alone (fi_machine) with one dot every 2 clocks. Events: "<frame> <name> <value>", names: coin s1 s2 fire tilt left right dip,
// "<frame> tap <name>" presses for 6 frames.
#include "Vfi_machine.h"
#include "Vfi_machine___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <set>
#include <map>
using namespace std;
static Vfi_machine t;
#define R t.rootp
#define M(x) R->fi_machine__DOT__##x
static unsigned char pic[266][640], crt[266][640];
static void clk(){ t.clk=0; t.eval(); t.clk=1; t.eval(); }
struct Ev{ long f; string n; int v; };
int main(int c,char**v){ setvbuf(stdout,0,_IOLBF,0);
 string rom=v[1]; long N=atol(v[2]); map<string,string> o; for(int i=3;i<c;i++){string s=v[i];size_t p=s.find('=');o[s.substr(0,p)]=s.substr(p+1);}
 vector<Ev> ev; if(o.count("ev")){FILE*f=fopen(o["ev"].c_str(),"r"); if(!f){puts("no event file");return 1;} char l[256],n[64],a[64];long q;while(fgets(l,256,f)){ if(sscanf(l,"%ld %63s %63s",&q,n,a)==3){ if(!strcmp(n,"tap")){ev.push_back({q,a,1});ev.push_back({q+6,a,0});}else ev.push_back({q,n,(int)strtol(a,0,!strcmp(n,"dip")?16:10)}); } }fclose(f);}
 set<long> snap; if(o.count("snap")){ char*s=strdup(o["snap"].c_str()); for(char*p=strtok(s,",");p;p=strtok(0,",")){long a,b,st=1;int k=sscanf(p,"%ld-%ld/%ld",&a,&b,&st);if(k==1)b=a;for(long i=a;i<=b;i+=st)snap.insert(i);} }
 string out=o.count("out")?o["out"]:"."; FILE*lg=o.count("log")?fopen(o["log"].c_str(),"wb"):0;
 t.v8275=o.count("v8275"); t.shot_speed=o.count("spd")?stoi(o["spd"]):0; t.dip=(o.count("dip")?strtol(o["dip"].c_str(),0,16):0x3c)>>2;
 t.rst=1; t.ce=0; FILE*f=fopen(rom.c_str(),"rb"); if(!f){puts("no rom");return 1;} int ch,a=0; while((ch=fgetc(f))!=EOF){t.dl_wr=1;t.dl_addr=a++;t.dl_data=ch;clk();} t.dl_wr=0; fclose(f);
 for(int i=0;i<12;i++){t.ce=i%3==2;clk();} t.rst=0;
 long fr=0; unsigned op=0; long cnt[8]={0}; string kinds; long steals=0,rstf=0; int ph=0; unsigned prevhit=0; long hits[7]={0}; long dcyc=0;
 int dv=o.count("div")?stoi(o["div"]):2; bool stat=o.count("stat"); int olds=0;
 auto L=[&](int ty,int ad,int d){ if(lg){unsigned char b[8]={(unsigned char)op,(unsigned char)(op>>8),(unsigned char)(op>>16),(unsigned char)(op>>24),(unsigned char)ty,(unsigned char)ad,(unsigned char)(ad>>8),(unsigned char)d};fwrite(b,1,8,lg);} };
 auto apply=[&]{ for(auto&e:ev)if(e.f==fr){ if(e.n=="coin")t.coin=e.v; else if(e.n=="s1")t.start1=e.v; else if(e.n=="s2")t.start2=e.v; else if(e.n=="fire")t.fire=e.v; else if(e.n=="tilt")t.tilt=e.v; else if(e.n=="left")t.left=e.v; else if(e.n=="right")t.right=e.v; else if(e.n=="dip")t.dip=e.v>>2; else printf("? %s\n",e.n.c_str()); } };
 apply();
 while(fr<N){
  bool ce=ph>=dv-1; ph=ce?0:ph+1; t.ce=ce; t.clk=0; t.eval();
  bool fe=false;
  if(ce){ if(t.de){pic[t.v][t.h]=t.px; crt[t.v][t.h]=(M(crt_sh)>>15&1)&(t.v8275?M(run75):1);} fe=t.frame_end; }
  // bus events, before the clock edge
  if(M(mwr))L('W',M(cpu_a),M(cpu_do)); if(M(iowr)){L('O',M(cpu_a)&255,M(cpu_do)); }
  if(M(xfer)&&(M(dack)&1)){ L('C',M(vcnt),M(mem_q)); if(M(tc))L('F',0,0); } if(M(iordstb))L('I',M(cpu_a)&255,M(cpu_di));
  bool rim=0; int pr=R->fi_machine__DOT__cpu__DOT__ir;
  t.clk=1; t.eval();
  if(R->fi_machine__DOT__cpu__DOT__dbg_op){ op++; }
  if(R->fi_machine__DOT__cpu__DOT__dbg_int){ int k=R->fi_machine__DOT__cpu__DOT__dbg_kind; cnt[k]++; int vec=0; if(k==0){int ir=M(pic__DOT__irr)&~M(pic__DOT__imr);vec=__builtin_ctz(ir|256); hits[vec<7?vec:0]++;} L('Q',k,vec); }
  if(R->fi_machine__DOT__cpu__DOT__dbg_op && R->fi_machine__DOT__cpu__DOT__ir==0x20) L('S',0,(M(sid_l)<<7)|(R->fi_machine__DOT__cpu__DOT__i75<<6)|(M(rst65_l)<<5)|(M(rst55_l)<<4));
  
  if(fe&&lg){ unsigned q=2166136261U; for(auto&r:crt)for(int i=0;i<640;i++)q=(q^r[i])*16777619U; q=(q^(q>>24))&0xffffff; L('P',q&0xffff,q>>16); }
   if(fe){
   if(snap.count(fr)){ char n[300]; snprintf(n,300,"%s/f%06ld.pgm",out.c_str(),fr); FILE*g=fopen(n,"wb"); fprintf(g,"P5 640 266 255\n"); for(auto&r:pic)for(int i=0;i<640;i++)fputc(r[i]?255:0,g); fclose(g); }
   if(stat&&fr%60==0) printf("f%ld op%u pc%04X rst75 %ld intr %ld coin %ld st %ld trap %ld | hit fire%ld shcrt%ld shshot%ld gun%ld low%ld inv%ld top%ld snd%02X\n",fr,op,R->fi_machine__DOT__cpu__DOT__pc,cnt[3],cnt[0],cnt[2],cnt[1],cnt[4],hits[0],hits[1],hits[2],hits[3],hits[4],hits[5],hits[6],t.snd);
   fr++; apply();
  }
 }
 if(lg)fclose(lg); printf("%ld frames, %u instructions; RST7.5 %ld INTR %ld RST6.5 %ld RST5.5 %ld TRAP %ld; fire %ld, bomb on shield %ld, shot on shield %ld, gun %ld, bottom %ld, shot on character %ld, top %ld\n",fr,op,cnt[3],cnt[0],cnt[2],cnt[1],cnt[4],hits[0],hits[1],hits[2],hits[3],hits[4],hits[5],hits[6]);
}
