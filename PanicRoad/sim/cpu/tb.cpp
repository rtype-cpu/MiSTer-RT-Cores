// cpu8086 against recordings of a real 8088: registers and memory. The clocks differ, this one has a word bus
#include "Vcpu8086.h"
#include "Vcpu8086___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
#include <vector>
#include <map>
#include <array>
#include <string>
#include <cstdint>
#include <cstdlib>
#pragma pack(push,1)
struct Hdr{char name[16];uint16_t r0[14],r1[14];uint16_t mask,n0,n1,nq,nc;};
struct Ram{uint32_t a;uint8_t d;}; struct Cyc{uint32_t a;uint8_t t,q;};
#pragma pack(pop)
static uint8_t mem[1<<20];
#define P(x) top->rootp->cpu8086__DOT__##x
int main(int c,char**v){
  int show=c>2?atoi(v[2]):0; const char*filt=c>3?v[3]:0;
  FILE*f=fopen(v[1],"rb"); std::vector<uint8_t> d; fseek(f,0,2); d.resize(ftell(f)); rewind(f); if(fread(d.data(),1,d.size(),f)!=d.size())return 1;
  auto top=new Vcpu8086; size_t p=0;
  struct S{int n=0,bad=0,cyc=0,exact=0;long len=0,diff=0;}; std::map<std::string,S> st; S all;
  auto tick=[&](){top->clk=0;top->eval();top->clk=1;top->eval();};
  top->ce=1;top->go=1;top->intr=0;top->nmi=0;
  while(p<d.size()){
    Hdr*h=(Hdr*)&d[p];p+=sizeof(Hdr);Ram*r=(Ram*)&d[p];p+=5*(h->n0+h->n1);uint8_t*q=&d[p];p+=4;Cyc*cy=(Cyc*)&d[p];p+=6*h->nc;
    std::string nm(h->name,strnlen(h->name,16)); std::string op=nm.substr(0,nm.find(' '));
    if(filt&&op!=filt)continue;
    memset(mem,0x90,sizeof mem);for(int i=0;i<h->n0;i++)mem[r[i].a&0xfffff]=r[i].d;
    top->reset_n=0;for(int i=0;i<4;i++)tick();top->reset_n=1;top->clk=0;top->eval();top->clk=0;top->eval();
    uint16_t*R=h->r0;P(AX)=R[0];P(CX)=R[1];P(DX)=R[2];P(BX)=R[3];P(SP)=R[4];P(BP)=R[5];P(SI)=R[6];P(DI)=R[7];P(ES)=R[8];P(CS)=R[9];P(SS)=R[10];P(DS)=R[11];P(F)=R[13];P(delay_interrupt)=0;P(F1)=0;P(BPE)=0;
    int nq=h->nq;uint32_t cs=R[9]*16;
    P(q_rptr)=0;
    if(nq){for(int i=0;i<nq;i++)P(q_mem)[i]=q[i];P(q_cnt)=nq;P(q_wptr)=nq;P(IP)=R[12]+nq;P(tc)=0;}
    else{P(q_mem)[0]=mem[(cs+R[12])&0xfffff];P(q_cnt)=1;P(q_wptr)=1;P(IP)=R[12]+1;P(tc)=0;}
    P(loader_state)=0;P(sch)=0;if(getenv("DBG"))printf("start %s nq %d tc %d addr %05x want %05x reset %d\n",nm.c_str(),nq,P(tc),top->addr,(cs+(uint16_t)(R[12]+1))&0xfffff,top->reset_n);
    std::string tr;int firstdiff=-1,k=-1,len=-1;int prevq=0;bool halted=false;int nF=0;int lim=h->nc+400;int nFr=0;for(int i=0;i<h->nc;i++)nFr+=(cy[i].q&15)==1;
    std::vector<std::array<uint32_t,3>> log;
    // clock -1 takes the first byte
    for(;k<lim;k++){
      top->clk=0;top->eval();
      if(top->rd||top->inta)top->din=mem[top->addr&~1]|mem[top->addr|1]<<8; else top->din=0xffff;if(getenv("DBG")&&k<14)printf("%d addr %05x tc %d ld %d rome %d stall %d uc %06x ARCR %x %x ip %x q %d/%d/%d sch %d\n",k,top->addr,P(tc),P(loader_state),P(ROME),P(stall),P(uc),P(AR),P(CR),P(IP),P(q_cnt),P(q_rptr),P(q_wptr),P(sch));
      if(top->io)top->din=0xffff;
      top->eval();
      int tc=P(tc);int fc=P(FC),sc=P(SC);int pop=P(q_pop)?((fc&&!(sc&&0))?1:2):0;
      if(P(q_pop)&&fc&&P(loader_state)!=2&&P(loader_state)!=0)pop=1;
      if(k>=0){log.push_back({(uint32_t)tc,(uint32_t)top->addr,(uint32_t)prevq});
        if(prevq==1&&++nF>nFr){len=k;break;}}
      if(top->wr&&!top->io){if(top->be&1)mem[top->addr&~1]=top->dout;if(top->be&2)mem[top->addr|1]=top->dout>>8;}
      prevq=pop; if(P(ROME)&&!P(stall)&&P(FLUSH))prevq=3;
      top->clk=1;top->eval();
      if(!P(not_halted)&&k>h->nc+4){halted=true;len=h->nc;break;}
    }
    // prefixes make further F marks: go on until as many as recorded
    bool ok=true;std::string why;
    // registers: at the start of the next instruction, without its byte; an overlapped last microinstruction may still be running
    for(int i=0;i<3;i++){top->clk=0;top->eval();if(top->rd)top->din=mem[top->addr&~1]|mem[top->addr|1]<<8;top->eval();top->clk=1;top->eval();}
    uint16_t*X=h->r1;uint16_t g[14]={(uint16_t)P(AX),(uint16_t)P(CX),(uint16_t)P(DX),(uint16_t)P(BX),(uint16_t)P(SP),(uint16_t)P(BP),(uint16_t)P(SI),(uint16_t)P(DI),(uint16_t)P(ES),(uint16_t)P(CS),(uint16_t)P(SS),(uint16_t)P(DS),0,(uint16_t)P(F)};
    static const char*rn[]={"ax","cx","dx","bx","sp","bp","si","di","es","cs","ss","ds","ip","fl"};
    if(!halted)for(int i=0;i<14;i++){if(i==12)continue;uint16_t m=i==13?h->mask&0xfd5:0xffff;if((g[i]^X[i])&m){ok=false;char b[64];sprintf(b," %s=%04x/%04x",rn[i],g[i],X[i]);why+=b;}}
    for(int i=0;i<h->n1;i++){Ram&z=r[h->n0+i];if(mem[z.a&0xfffff]!=z.d){ok=false;char b[64];sprintf(b," [%05x]=%02x/%02x",z.a,mem[z.a&0xfffff],z.d);why+=b;}}
    bool ex=len==h->nc;int nd=-1;
    for(int i=0;i<h->nc&&i<(int)log.size();i++){int q2=cy[i].q&15;if((int)log[i][0]!=cy[i].t||(cy[i].t==1&&log[i][1]!=(cy[i].a&0xfffff))||(int)log[i][2]!=q2){nd=i;ex=false;break;}}
    S&s=st[op];s.n++;all.n++;s.bad+=!ok;all.bad+=!ok;s.cyc+=len==h->nc;all.cyc+=len==h->nc;s.exact+=ex;all.exact+=ex;s.len+=h->nc;all.len+=h->nc;s.diff+=len-h->nc;all.diff+=len-h->nc;
    if(show>0&&(!ok||(show>=100?!ex:len!=h->nc))){show--;printf("%s q%d len %d/%d first difference %d%s\n",nm.c_str(),nq,len,h->nc,nd,why.c_str());
      for(int i=0;i<(int)log.size()||i<h->nc;i++){printf("   %2d ",i);if(i<(int)log.size())printf("T%d %05x %c",log[i][0],log[i][1],"-FSE"[log[i][2]]);else printf("          ");printf("  | ");if(i<h->nc)printf("T%d %05x %c",cy[i].t,cy[i].a&0xfffff,"-FSE"[cy[i].q&15]);printf("\n");}}
  }
  for(auto&e:st)printf("%-6s n %4d wrong %4d same length %4d every clock same %4d mean length %.1f error %+.2f\n",e.first.c_str(),e.second.n,e.second.bad,e.second.cyc,e.second.exact,(double)e.second.len/e.second.n,(double)e.second.diff/e.second.n);
  printf("ALL n %d wrong %d same length %d every clock same %d, clocks %ld error %+ld\n",all.n,all.bad,all.cyc,all.exact,all.len,all.diff);
}
