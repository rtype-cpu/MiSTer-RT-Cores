// Runs the whole board (rtl/board.sv) on a ROM image.
//   tb_board <romdir> <first 0|1> <prot> <frames> <outdir> [frame,frame,...] [inputs]
// romdir: prg.bin fg.bin bg.bin rot.bin spr.bin snd.bin (sim/make_rom.py)
// inputs: frame:P|S:mask:length;...   DSW, LAT, FLIP, NV (settings file) come from the environment
#include "Vboard.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <set>
#include <sys/mman.h>
#include <sys/stat.h>
#include <fcntl.h>
using namespace std;
struct Rom{const uint8_t*p=0;size_t n=0;void open(const string&f){int d=::open(f.c_str(),O_RDONLY);if(d<0){fprintf(stderr,"no %s\n",f.c_str());return;}struct stat s;fstat(d,&s);n=s.st_size;p=(const uint8_t*)mmap(0,n,PROT_READ,MAP_PRIVATE,d,0);}
 uint64_t g(uint32_t a,bool wrap=true){if(!n)return ~0ull;size_t b=(size_t)a*8;if(wrap)b%=n;else if(b+8>n)return ~0ull;uint64_t x;memcpy(&x,p+b,8);return x;}};
int main(int c,char**v){
 string d=v[1],o=v[5];Rom prg,fg,bg,ro,sp,sn;prg.open(d+"/prg.bin");fg.open(d+"/fg.bin");bg.open(d+"/bg.bin");ro.open(d+"/rot.bin");sp.open(d+"/spr.bin");sn.open(d+"/snd.bin");
 int N=atoi(v[4]);set<int>want;if(c>6)for(char*s=strtok(v[6],",");s;s=strtok(0,","))want.insert(atoi(s));
 struct I{int f;char p;int m,n;};vector<I>in;if(c>7)for(char*s=strtok(v[7],";");s;s=strtok(0,";")){I i;if(sscanf(s,"%d:%c:%x:%d",&i.f,&i.p,&i.m,&i.n)==4)in.push_back(i);}
 auto E=[](const char*n,int x){char*e=getenv(n);return e?(int)strtol(e,0,0):x;};
 auto*t=new Vboard;int lat=E("LAT",7),dsw=E("DSW",0xffff);t->first=atoi(v[2]);t->prot=atoi(v[3]);t->dsw=dsw;t->flip_osd=E("FLIP",0);t->layer_off=E("OFF",0);t->hpos=E("HPOS",0)&31;t->shorter=E("SHORT",0);
 mkdir(o.c_str(),0777);FILE*au=fopen((o+"/snd.s16").c_str(),"wb");vector<uint8_t>px;int fr=0,vbp=0,who=-1,bt=0,sb=0,maxw=0,lateall=0;long ks=0,frk=0,stall=0;
 vector<uint8_t>nv(16384,0);if(char*e=getenv("NV")){FILE*f=fopen(e,"rb");if(f){if(fread(nv.data(),1,nv.size(),f)){}fclose(f);}}
 FILE*st=fopen((o+"/frames.txt").c_str(),"w");uint32_t crc=0;
 for(long k=0;fr<N;k++){
  t->clk=0;t->eval();bool q[5]={(bool)t->fg_req,(bool)t->bg_req,(bool)t->ro_req,(bool)t->prg_req,(bool)t->sp_req};uint32_t A[5]={t->fg_ra,t->bg_ra,t->ro_ra,t->prg_ra,t->sp_ra};bool sq=t->snd_req;uint32_t sa=t->snd_ra;
  t->clk=1;t->eval();t->fg_ok=t->bg_ok=t->ro_ok=t->prg_ok=t->sp_ok=t->snd_ok=0;
  if(who<0){for(int i=0;i<5;i++)if(q[i]){who=i;bt=lat;break;}}
  else if(--bt==0){if(q[who])switch(who){case 0:t->tile_rd=fg.g(A[0]);t->fg_ok=1;break;case 1:t->tile_rd=bg.g(A[1]);t->bg_ok=1;break;case 2:t->tile_rd=ro.g(A[2]);t->ro_ok=1;break;case 3:t->prg_rd=prg.g(A[3]);t->prg_ok=1;break;case 4:t->sp_rd=sp.g(A[4]);t->sp_ok=1;}who=-1;}
  if(sq){if(++sb==25){t->snd_rd=sn.g(sa,false);t->snd_ok=1;sb=0;}}else sb=0;
  if(k<8192){t->reset=1;t->nv_we=1;t->nv_a=k;t->nv_d=nv[2*k]|nv[2*k+1]<<8;}else{t->nv_we=0;t->reset=k<20000;}
  if(k%1000==0){int16_t s[2]={(int16_t)t->left,(int16_t)t->right};fwrite(s,2,2,au);}
  if(t->ce_pix){if(!t->vb&&!t->hb){uint32_t p=t->r<<16|t->g<<8|t->b;crc=crc*31+p;if(want.count(fr+1)){px.push_back(t->r);px.push_back(t->g);px.push_back(t->b);}}
   if(t->dbg_words>maxw)maxw=t->dbg_words;
   if(t->vb&&!vbp){fr++;int ip=0xffcf,is=0xffff;for(auto&i:in)if(fr>=i.f&&fr<i.f+i.n)(i.p=='P'?ip:is)^=i.m;t->in_players=ip;t->in_system=is;
    fprintf(st,"%d %.4f %08x words %d late %x addr %06x halt %d\n",fr,k/48e6,crc,maxw,t->late,t->dbg_addr,t->dbg_halted);crc=0;maxw=0;
    if(want.count(fr)&&px.size()){char n[64];sprintf(n,"/s%05d.ppm",fr);FILE*f=fopen((o+n).c_str(),"wb");fprintf(f,"P6 %d %d 255\n",320,(int)(px.size()/960));fwrite(px.data(),1,px.size(),f);fclose(f);}px.clear();}
   vbp=t->vb;}
 }
 fclose(st);fclose(au);
 // settings memory
 t->nv_we=0;FILE*f=fopen((o+"/nv.bin").c_str(),"wb");for(int i=0;i<8192;i++){t->nv_a=i;t->reset=1;for(int j=0;j<3;j++){t->clk=0;t->eval();t->clk=1;t->eval();}fputc(t->nv_q&255,f);fputc(t->nv_q>>8,f);}fclose(f);
 return 0;}
