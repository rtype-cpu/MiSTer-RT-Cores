// v25 against recordings of a real V20: registers, flags and memory after each instruction
#include "Vv25.h"
#include "Vv25___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
#include <vector>
#include <map>
#include <string>
#include <cstdlib>
#pragma pack(push,1)
struct Hdr{char name[16];uint16_t r0[14],r1[14],mask,n0,n1;}; struct Ram{uint32_t a;uint8_t d;};
#pragma pack(pop)
static uint8_t mem[1<<20];
double sc_time_stamp(){return 0;}
#define P(x) top->rootp->v25__DOT__##x
int main(int c,char**v){
  int show=c>2?atoi(v[2]):0;const char*filt=c>3?v[3]:0;FILE*f=fopen(v[1],"rb");std::vector<uint8_t>d;fseek(f,0,2);d.resize(ftell(f));rewind(f);if(fread(d.data(),1,d.size(),f)!=d.size())return 1;
  auto top=new Vv25;auto tick=[&](){top->x_ack=0;if(top->x_req&&rand()%3){top->x_ack=1;if(top->x_wr)mem[top->x_a]=top->x_d;top->x_q=mem[top->x_a];}
    top->eval();top->clk=0;top->eval();top->clk=1;top->eval();};
  // ax cx dx bx sp bp si di es cs ss ds
  static const int pos[12]={15,14,13,12,11,10,9,8,7,6,5,4};static const char*rn[]={"ax","cx","dx","bx","sp","bp","si","di","es","cs","ss","ds","ip","fl"};
  top->run=1;top->ce16=1;top->intp0=0;
  struct S{int n=0,bad=0,odd=0,shown=0;};std::map<std::string,S>st;S all;
  for(size_t p=0;p<d.size();){
    Hdr*h=(Hdr*)&d[p];p+=sizeof(Hdr);Ram*r=(Ram*)&d[p];p+=5*(h->n0+h->n1);std::string op(h->name,strnlen(h->name,16));if(filt&&op!=filt)continue;
    bool skip=false;for(int i=0;i<h->n0+h->n1;i++)if((r[i].a>>9)==0x7ff)skip=true;if(skip)continue;
    memset(mem,0x90,sizeof mem);for(int i=0;i<h->n0;i++)mem[r[i].a&0xfffff]=r[i].d;
    top->reset=1;tick();tick();top->reset=0;while(P(st)!=2)tick();
    uint16_t*R=h->r0;for(int i=0;i<12;i++){P(ram_a__DOT__mem)[112+pos[i]]=R[i];P(ram_b__DOT__mem)[112+pos[i]]=R[i];}
    int F=R[13];P(ip)=R[12];P(cf)=F&1;P(pf)=F>>2&1;P(af)=F>>4&1;P(zf)=F>>6&1;P(sf)=F>>7&1;P(tf)=0;P(ief)=F>>9&1;P(df)=F>>10&1;P(of)=F>>11&1;P(mf)=1;P(f0)=0;P(f1)=0;P(ibrk)=1;P(pck)=2;P(bank)=7;P(debt)=0;top->eval();
    int starts=0,k=0;bool odd=false;for(;k<200000;k++){tick();if(P(debt)>0)P(debt)=0;odd|=top->odd;if(top->dbg_start&&++starts==2)break;if(P(halted)&&P(st)==2&&k>50)break;}
    bool ok=k<200000;std::string why=ok?"":" hangs";uint16_t*X=h->r1;for(int i=0;i<4&&0;i++)tick();
    int fl=P(cf)|2|P(pf)<<2|P(af)<<4|P(zf)<<6|P(sf)<<7|P(ief)<<9|P(df)<<10|P(of)<<11;
    for(int i=0;i<14;i++){int g=i<12?P(ram_a__DOT__mem)[112+pos[i]]:i==12?(int)P(ip):fl;int m=i==13?h->mask&0xed5:0xffff;if((g^X[i])&m){ok=false;char b[64];sprintf(b," %s=%04x/%04x",rn[i],g,X[i]);why+=b;}}
    for(int i=0;i<h->n1;i++){Ram&z=r[h->n0+i];if(mem[z.a&0xfffff]!=z.d){ok=false;char b[64];sprintf(b," [%05x]=%02x/%02x",z.a,mem[z.a&0xfffff],z.d);why+=b;}}
    S&s=st[op];s.n++;all.n++;s.bad+=!ok;all.bad+=!ok;s.odd+=odd;
    if(!ok&&s.shown++<show){printf("%s:",op.c_str());uint32_t a=R[9]*16+R[12];for(int i=0;i<6;i++)printf(" %02x",mem[(a+i)&0xfffff]);for(int i=0;i<14;i++)printf(" %s %04x",rn[i],R[i]);printf(" |%s\n",why.c_str());}
  }
  for(auto&e:st)if(e.second.bad||e.second.odd)printf("%-6s n %4d wrong %4d odd %d\n",e.first.c_str(),e.second.n,e.second.bad,e.second.odd);
  printf("ALL n %d wrong %d\n",all.n,all.bad);
}
