// Runs the whole board (rtl/board.sv) on a ROM image laid out as in rtl/mem.sv.
//   tb_board <raw.bin> <frames> <outdir> [frame,frame,...] [inputs]
// inputs: frame:0|1:mask:length;...   DSW, LAT, NV (settings file) and MAMETIME (built with MAMEMODE=1) come from the environment
// Writes the asked pictures, the sound (clk / 1000), and a log of the
// writes to the sound chips, the video registers and the settings memory.
#ifdef FULL                                    // with rtl/mem.sv and a model of the SDRAM chip
#include "Vfull.h"
#include "Vfull___024root.h"
#define Vboard Vfull
#elif defined(COINS)                            // with rtl/controls.sv
#include "Vcoins.h"
#define Vboard Vcoins
#else
#include "Vboard.h"
#endif
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <set>
#include <sys/stat.h>
#ifdef COINS
#define COIN t->coin
#else
static int nocoin;
#define COIN nocoin
#endif
using namespace std;
int main(int c,char**v){
 string o=v[3];vector<uint8_t>rom(0x8a0000+8,0);{FILE*f=fopen(v[1],"rb");if(!f||!fread(rom.data(),1,0x8a0000,f)){fprintf(stderr,"no ROM image\n");return 1;}fclose(f);}
 auto G=[&](uint32_t b){uint64_t x=0;if(b+8<=rom.size())memcpy(&x,&rom[b],8);return x;};
 int N=atoi(v[2]);set<int>want;if(c>4)for(char*s=strtok(v[4],",");s;s=strtok(0,","))want.insert(atoi(s));
 struct I{int f,p,m,n;};vector<I>in;if(c>5)for(char*s=strtok(v[5],";");s;s=strtok(0,";")){I i;if(sscanf(s,"%d:%d:%x:%d",&i.f,&i.p,&i.m,&i.n)==4)in.push_back(i);}
 auto E=[](const char*n,int x){char*e=getenv(n);return e?(int)strtol(e,0,0):x;};
 auto*t=new Vboard;int lat=E("LAT",14),lat2=(lat+1)/2;t->dsw=E("DSW",0xffff);t->in0=0xffff;t->in1=0xffff;t->pause=0;
#ifdef FULL
 for(int i=0;i<0x450000;i++)t->rootp->full__DOT__u_mem__DOT__m[i]=rom[2*i]|rom[2*i+1]<<8;
 t->init=1;
#endif
 mkdir(o.c_str(),0777);FILE*au=fopen((o+"/snd.s16").c_str(),"wb"),*st=fopen((o+"/frames.txt").c_str(),"w"),*lg=fopen((o+"/snd.txt").c_str(),"w"),*rl=fopen((o+"/raster.txt").c_str(),"w");
 vector<uint8_t>px,nv(128,255);if(char*e=getenv("NV")){FILE*f=fopen(e,"rb");if(f){if(fread(nv.data(),1,128,f)){}fclose(f);}}
 int fr=0,vbp=1,maxw=0,b0=0,b1=0,b2=0,who=0,line=0,hbp=0;uint32_t crc=0;long wd=0;uint16_t reg[128]={0};int prev[2]={-1,-1};
 // PAUSE=seed pauses now and then for up to 40 pictures; inputs and the last column count the pictures that were not paused
 int gf=0,pl=-1,lr=E("LATR",0),seed=E("PAUSE",0),pc=seed?30:-1;srand(seed?seed:E("SEED",1));
 // LATR=n makes every program read take up to n-1 clocks longer, at random (SEED)
 // TRACE=first:last writes the program ROM addresses of those frames
 // COINS=n (built with COINS=1): n coins at random moments from frame 290 on, about half of them with a pause inside the pulse
 int cn=E("COINS",0),cl=-1,cu=0,cg=0,cp=0,cc=0;FILE*cf=cn?fopen((o+"/coins.txt").c_str(),"w"):0;if(cn)pc=-1;
 uint32_t watch=E("WATCH",0);            // byte whose writes go to coins.txt, the game's credits
 // RESETS=seed: one reset at a random clock, in frames RFROM to RTO-1, for a random time; the run ends 250 pictures after it.
 // An answer still on its way at that moment comes LATHOLD clocks later (to see how much later is too late).
 int rs=E("RESETS",0),rlen=0,hold=E("LATHOLD",0);long rat=-1,rend=-1;if(rs){srand(rs*7919);int a=E("RFROM",1),b=E("RTO",205);rat=(long)((a+(b-a)*(rand()/(RAND_MAX+1.0)))*268*448*7);rat+=rand()%1000;rlen=rand()&1?1+rand()%40:1000+rand()%100000;}
 uint32_t pl0=0,pl1=0,pl2=0;            // the memory answers the address it was asked for, wanted or not, as rtl/mem.sv does
 int tr0=1<<30,tr1=0;FILE*tf=0;uint32_t la=~0u;if(char*e=getenv("TRACE"))if(sscanf(e,"%d:%d",&tr0,&tr1)==2)tf=fopen((o+"/trace.bin").c_str(),"wb");
 double T=1/(getenv("MAMETIME")?96e6:100.227273e6);
 for(long k=0;fr<N;k++){                      // k counts clk2x
  bool half=!(k&1);
  t->clk2x=0;if(!half)t->clk=0;t->eval();
  // requests as they stand before the edge
  bool pq=t->prg_req;uint32_t pa=t->prg_ra;
  bool q[4]={(bool)t->snd_req,(bool)t->fg_req,(bool)t->b0_req,(bool)t->b1_req};
  uint32_t qa[4]={0x600000u+t->snd_ra*8,0x880000u+t->fg_ra*8,0x200000u+(t->b0_bank<<19)+t->b0_ra*8,0x300000u+(t->b1_bank<<19)+t->b1_ra*8};
  bool sq=t->sp_req;uint32_t sa=0x400000+t->sp_ra*8;
  t->clk2x=1;if(half)t->clk=1;t->eval();
  if(tf&&fr>=tr0&&fr<=tr1&&t->dbg_addr!=la){la=t->dbg_addr;uint32_t w[2]={la,(uint32_t)k};fwrite(w,4,2,tf);}
  if(t->dbg_we){uint32_t a=t->dbg_addr;uint16_t d=t->dbg_d;if(cf&&(a|1)==watch)fprintf(cf,"%d game %d credits %d\n",fr,gf,d&255);
   if(a>=0xd80010&&a<0xd80078){int i=(a>>1)&63;if(reg[i]!=d){reg[i]=d;fprintf(rl,"%d %d %06X %04X\n",fr,line,a,d);}}
   if(a>=0xd80088&&a<0xd800d0){int i=a==0xd80088?0:a==0xd8008a?1:-1;if(i<0||prev[i]!=d>>8){if(i>=0)prev[i]=d>>8;fprintf(lg,"%d %.7f %06X %02X\n",fr,k*T,a,d>>8);}}}
  t->prg_ok=0;if(b0){if(--b0==0){t->prg_rd=G(pl0*8);t->prg_ok=1;}}else if(pq&&!t->prg_ok&&t->prg_req){pl0=pa;b0=lat+(lr?rand()%lr:0);}
  if(half){
   bool spk=t->sp_ok,tk=t->snd_ok||t->fg_ok||t->b0_ok||t->b1_ok;
   t->snd_ok=t->fg_ok=t->b0_ok=t->b1_ok=0;t->sp_ok=0;
   if(b1){if(--b1==0){t->tile_rd=t->snd_rd=G(pl1);(who==0?t->snd_ok:who==1?t->fg_ok:who==2?t->b0_ok:t->b1_ok)=1;}}
   else if(!tk)for(int i=0;i<4;i++)if(q[i]){who=i;pl1=qa[i];b1=lat2;break;}
   if(b2){if(--b2==0){t->sp_rd=G(pl2);t->sp_ok=1;}}else if(sq&&!spk){pl2=sa;b2=lat2;}
   long h=k/2;
#ifdef FULL
   t->init=h<20;
#endif
   if(h<64){t->reset=1;t->nv_we=1;t->nv_a=h;t->nv_d=nv[2*h]|nv[2*h+1]<<8;}else{t->nv_we=0;t->reset=h<9000;}
   if(rat>=0&&h==rat&&(rs&1)&&!b0)rat++;   // every second one waits for a program read under way
   if(rat>=0&&h==rat){N=fr+E("RAFTER",250);if(b0)b0+=hold;rend=h+rlen;FILE*f=fopen((o+"/reset.txt").c_str(),"w");fprintf(f,"reset frame %d line %d clock %ld length %d program read under way %d other reads %d %d\n",fr,line,h,rlen,b0,b1,b2);fclose(f);}
   if(h<rend)t->reset=1;
   if(h%1000==0){int16_t s=t->audio;fwrite(&s,2,1,au);}
   if(t->ce_pix){
    if(!t->vb&&!t->hb){uint32_t p=t->r<<16|t->g<<8|t->b;crc=crc*31+p;if(want.count(fr)){px.push_back(t->r);px.push_back(t->g);px.push_back(t->b);}}
    if(t->hb&&!hbp){line++;if(line==pl){t->pause=!t->pause;pl=-1;if(cf)fprintf(cf,"%d game %d pause %d\n",fr,gf,t->pause);}
     if(line==cl){COIN=1;cl=-1;cc++;fprintf(cf,"%d game %d press %d%s\n",fr,gf,cc,t->paused?" while paused":"");}}hbp=t->hb;if(t->dbg_words>maxw)maxw=t->dbg_words;
    if(t->vb&&!vbp){char n[64];
     fprintf(st,"%d %.4f %08x words %d late %x addr %06x halt %d wd %d game %d\n",fr,k*T,crc,maxw,t->late,t->dbg_addr,t->dbg_halted,t->dbg_wdog,gf);crc=0;maxw=0;line=0;
     fflush(st);if(want.count(fr)&&px.size()){snprintf(n,64,"/s%05d.ppm",fr);FILE*f=fopen((o+n).c_str(),"wb");fprintf(f,"P6 320 %d 255\n",(int)(px.size()/960));fwrite(px.data(),1,px.size(),f);fclose(f);}px.clear();
     fr++;if(!t->pause)gf++;if(pc>=0&&--pc<=0){pl=20+rand()%180;pc=t->pause?(cn?4+rand()%12:20+rand()%100):1+rand()%(cn?20:40);}
     if(cn&&fr>=290){if(pc<0)pc=5;if(cu&&--cu==0)COIN=0;if(!cu&&cl<0&&cp<cn&&gf>=cg&&rand()%3==0){cl=1+rand()%200;cu=2+rand()%20;cg=gf+11;cp++;if(!t->pause&&pl<0&&rand()%3)pc=1+rand()%5;}}
     int i0=0xffff,i1=0xffff;for(auto&i:in)if(gf>=i.f&&gf<i.f+i.n)(i.p?i1:i0)^=i.m;t->in0=i0;t->in1=i1;
    }
    vbp=t->vb;}
  }
 }
 if(tf)fclose(tf);fclose(st);fclose(au);fclose(lg);fclose(rl);if(cf)fclose(cf);
 t->nv_we=0;t->reset=0;FILE*f=fopen((o+"/nv.bin").c_str(),"wb");for(int i=0;i<64;i++){t->nv_a=i;for(int j=0;j<3;j++){t->clk=0;t->eval();t->clk=1;t->eval();}fputc(t->nv_q&255,f);fputc(t->nv_q>>8,f);}fclose(f);
 t->final();fflush(stdout);return 0;}
