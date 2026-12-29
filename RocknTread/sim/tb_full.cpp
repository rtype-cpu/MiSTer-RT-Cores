// A game from power-on with the real memory side (sim/board_mem.sv).
//   tb_full <romdir> <first 0|1> <prot> <frames> <outdir> [frames to save: a-b,c,...] [inputs]
// romdir and inputs as for tb_board. DSW, FLIP, HPOS, SHORT and NV come from the environment.
// PAUSE=<seed>,<number>,<first>,<last picture>,<longest, pictures> presses pause at random clocks, each for a random time (from 1.2 pictures
// on). Pictures, inputs, times and sound samples then count the game's own time: a run with pauses must give the files of the run without.
// Pictures shown while the game stands still go to held.txt, with the number of the picture before.
// Writes frames.txt, snd.s16 (48 kHz), nv.bin, pic.bin (the saved frames, 320x224
// RGB, numbers in pic.txt) and bus.bin: 16 bytes for each write to the palette,
// the video, system and sound registers, and each change in what the program
// reads from the switches: game time in clocks (8), address (4, bit 31 a read), data (2), byte enables (2). ram.bin: the 64 KB
// from 100000 (sprite list and work memory) after every 100th picture, low byte first.
#include "Vboard_mem.h"
#include "Vboard_mem___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <set>
#include <random>
#include <algorithm>
#include <sys/stat.h>
using namespace std;
static vector<uint8_t> load(const string&f){vector<uint8_t>v;FILE*h=fopen(f.c_str(),"rb");if(!h){fprintf(stderr,"no %s\n",f.c_str());exit(2);}fseek(h,0,2);v.resize(ftell(h));rewind(h);if(fread(v.data(),1,v.size(),h)!=v.size())exit(2);fclose(h);return v;}
int main(int c,char**v){
 string d=v[1],o=v[5];auto all=load(d+"/all.bin"),sn=load(d+"/snd.bin");int N=atoi(v[4]);set<int>want;
 if(c>6)for(char*s=strtok(v[6],",");s;s=strtok(0,",")){int a,b;int k=sscanf(s,"%d-%d",&a,&b);if(k<2)b=a;if(k>0)for(;a<=b;a++)want.insert(a);}
 struct I{int f;char p;int m,n;};vector<I>in;if(c>7)for(char*s=strtok(v[7],";");s;s=strtok(0,";")){I i;if(sscanf(s,"%d:%c%*[^:]:%x:%d",&i.f,&i.p,&i.m,&i.n)==4)in.push_back(i);else{fprintf(stderr,"input? %s\n",s);return 2;}}
 auto E=[](const char*n,int x){char*e=getenv(n);return e?(int)strtol(e,0,0):x;};
 auto*t=new Vboard_mem;t->first=atoi(v[2]);t->prot=atoi(v[3]);t->dsw=E("DSW",0xffff);t->flip_osd=E("FLIP",0);t->hpos=E("HPOS",0)&31;t->shorter=E("SHORT",0);
 {auto&m=t->rootp->board_mem__DOT__u_m__DOT__m;for(size_t i=0;i+1<all.size();i+=2)m[i/2]=all[i]|all[i+1]<<8;}
 #ifdef CHECK
 auto*R=t->rootp;{auto&m=R->board_mem__DOT__u_chk__DOT__rom;for(size_t i=0;i+1<all.size();i+=2)m[i/2]=all[i]|all[i+1]<<8;if(getenv("INJECT"))R->board_mem__DOT__u_m__DOT__m[E("INJECT",0)/2]^=1;}
 auto rep=[&](int f){auto&n=R->board_mem__DOT__u_chk__DOT__n;auto&b=R->board_mem__DOT__u_chk__DOT__bad;
  #define H(x) R->board_mem__DOT__u_b__DOT__##x
  printf("picture %d: wrong/compared 68000 words %u/%u, cache lines %u/%u, tiles %u/%u, sprites %u/%u; read in a write's clock: cache %u game RAM %u palette %u text %u background %u rotation %u priority %u saves %u+%u sprite list %u\n",f,b[0],n[0],b[1],n[1],b[2],n[2],b[3],n[3],
   H(c_hits),H(u_ram__DOT__hits),H(u_pal__DOT__hits),H(u_fg__DOT__hits),H(u_bg__DOT__hits),H(u_rot__DOT__hits),H(u_pri__DOT__hits),H(u_nvh__DOT__hits),H(u_nvl__DOT__hits),H(u_vid__DOT__u_spr__DOT__hits));fflush(stdout);};
 #endif
 mkdir(o.c_str(),0777);auto F=[&](const char*n){return fopen((o+"/"+n).c_str(),"wb");};FILE*au=F("snd.s16"),*st=F("frames.txt"),*bus=F("bus.bin"),*pc=F("pic.bin"),*pt=F("pic.txt");
 vector<uint8_t>nv(16384,0),px;if(char*e=getenv("NV"))nv=load(e);nv.resize(16384);
 struct PZ{long at,len;};vector<PZ>pz;if(char*e=getenv("PAUSE")){int s,n,a,b,m;if(sscanf(e,"%d,%d,%d,%d,%d",&s,&n,&a,&b,&m)!=5)return 2;mt19937_64 g(s);const double P=384*8*263;auto u=[&](double x,double y){return (long)((x+(y-x)*(double)(g()>>11)/9007199254740992.)*P);};
  while(n--){long q=u(a,b);pz.push_back({q,u(1.2,m)});}sort(pz.begin(),pz.end(),[](PZ x,PZ y){return x.at<y.at;});}
 size_t pi=0;long kg=0,fkg=0,pend=-1;bool fh=0,fs=1;FILE*hd=F("held.txt"),*rm=F("ram.bin");
 int fr=0,vbp=0,sb=0,maxw=0,ip=0xffcf,is=0xffff,late=0,lastd=-1;uint32_t crc=0;bool sq=0;uint32_t sa=0;
 for(long k=0;fr<N;k++){
  // inputs change after the edge, as registers do
  t->clk=1;t->clk2x=1;t->eval();t->clk2x=0;t->eval();
  bool held=t->held;if(!held)kg++;
  if(pend<0&&pi<pz.size()&&kg>=pz[pi].at){t->pause=1;pend=k+pz[pi].len;fprintf(hd,"pause %zu at game clock %ld, picture %d + %ld clocks, for %ld\n",pi+1,kg,fr,kg-fkg,pz[pi].len);}
  if(pend>=0&&k>=pend){t->pause=0;pend=-1;pi++;}
  t->snd_ok=0;if(t->snd_req&&!sq){if(++sb==25){size_t b=(size_t)t->snd_ra*8;uint64_t x=~0ull;if(b+8<=sn.size())memcpy(&x,&sn[b],8);t->snd_rd=x;t->snd_ok=1;sb=0;}}else sb=0;sq=t->snd_ok;
  t->init=k<20;if(k<8192){t->reset=1;t->nv_we=1;t->nv_a=k;t->nv_d=nv[2*k]|nv[2*k+1]<<8;}else{t->nv_we=0;t->reset=k<20000;}
  t->in_players=ip;t->in_system=is;
  if(t->t_wr||t->t_rd){uint32_t a=t->t_a,h=a>>16;bool w=t->t_wr;uint16_t q=w?t->t_d:t->t_q;
   if(w?(h==0x30||h==0x31||h==0xa3||h==0xa4||h==0xb4||h==0xb6||h==0xba):((a&~1u)==0xbe0008&&q!=lastd)){if(!w)lastd=q;struct{uint64_t t;uint32_t a;uint16_t d,b;}r={(uint64_t)kg,a|(w?0:0x80000000u),q,(uint16_t)t->t_be};fwrite(&r,16,1,bus);}}
  if(!held&&kg%1000==0){int16_t s[2]={(int16_t)t->left,(int16_t)t->right};fwrite(s,2,2,au);}
  if(t->ce_pix){if(!t->vb&&!t->hb){if(fs){fh=held;fs=0;}uint32_t p=t->r<<16|t->g<<8|t->b;crc=crc*31+p;if(want.count(fr+1)&&!fh){px.push_back(t->r);px.push_back(t->g);px.push_back(t->b);}}
   if(t->dbg_words>maxw)maxw=t->dbg_words;
   if(t->vb&&!vbp&&fh){fprintf(hd,"%d %08x\n",fr,crc);crc=0;maxw=0;fs=1;px.clear();}
   else if(t->vb&&!vbp){fr++;fs=1;fkg=kg;ip=0xffcf;is=0xffff;for(auto&i:in)if(fr>=i.f&&fr<i.f+i.n)(i.p=='P'?ip:is)^=i.m;
    fprintf(st,"%d %.4f %08x words %d late %x addr %06x halt %d ref %u bad %d\n",fr,kg/48e6,crc,maxw,t->late,t->dbg_addr,t->dbg_halted,t->refreshes,t->bad);crc=0;maxw=0;if(fr%20==0)fflush(st);
    if(fr%100==0){auto*Q=t->rootp;for(int i=0;i<32768;i++){fputc(Q->board_mem__DOT__u_b__DOT__u_ram__DOT__lo[i],rm);fputc(Q->board_mem__DOT__u_b__DOT__u_ram__DOT__hi[i],rm);}fflush(rm);}
 #ifdef CHECK
    if(fr%100==0||fr==N)rep(fr);
 #endif
    if(px.size()==320*224*3){fwrite(px.data(),1,px.size(),pc);fprintf(pt,"%d\n",fr);}px.clear();}
   vbp=t->vb;}
  t->clk=0;t->clk2x=1;t->eval();t->clk2x=0;t->eval();
 }
 t->nv_we=0;FILE*f=F("nv.bin");for(int i=0;i<8192;i++){t->nv_a=i;t->reset=1;for(int j=0;j<3;j++){t->clk=1;t->clk2x=1;t->eval();t->clk2x=0;t->eval();t->clk=0;t->clk2x=1;t->eval();t->clk2x=0;t->eval();}fputc(t->nv_q&255,f);fputc(t->nv_q>>8,f);}
 for(FILE*x:{au,st,bus,pc,pt,f,hd,rm})fclose(x);return 0;}
