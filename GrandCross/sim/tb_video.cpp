// Checks rtl/video.sv on its own: draws saved states and writes the pictures.
//   tb_video <raw.bin> <state>...      each state gives <state>.out (320x224 RGB)
// A state (sim/video_check.py): bg/text RAM 8192 words, palette 2048 words,
// sprite list 4096 bytes, then 224 lines of 52 registers, then the tile bank.
#include "Vvideo.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
using namespace std;
int main(int c,char**v){
 vector<uint8_t>rom(0x8a0008,0);{FILE*f=fopen(v[1],"rb");if(!f||!fread(rom.data(),1,0x8a0000,f))return 1;fclose(f);}
 auto G=[&](uint32_t b){uint64_t x=0;if(b+8<=rom.size())memcpy(&x,&rom[b],8);return x;};
 int lat=getenv("LAT")?atoi(getenv("LAT")):7;
 for(int a=2;a<c;a++){
  static uint16_t vr[8192],pal[2048],ln[224][52],bank;static uint8_t sp[4096];FILE*f=fopen(v[a],"rb");size_t n=fread(vr,2,8192,f)+fread(pal,2,2048,f)+fread(sp,1,4096,f)+fread(ln,2,224*52,f)+fread(&bank,2,1,f);fclose(f);if(n!=8192+2048+4096+224*52+1){fprintf(stderr,"bad state\n");return 1;}
  auto*t=new Vvideo;t->reset=1;t->gfx_bank=bank;for(int i=0;i<52;i++)t->regs[i]=ln[0][i];
  vector<uint8_t>px;int fr=0,vbp=1,L=0,b1=0,b2=0,who=0,maxw=0;
  for(long k=0;fr<4;k++){
   t->clk=0;t->eval();
   int va0=t->b0_va,va1=t->b1_va,vf=t->fg_va,la=t->sp_la,pa=t->pal_va;
   bool q[3]={(bool)t->fg_req,(bool)t->b0_req,(bool)t->b1_req};uint32_t qa[3]={0x880000u+t->fg_ra*8,0x200000u+(t->b0_bank<<19)+t->b0_ra*8,0x300000u+(t->b1_bank<<19)+t->b1_ra*8};
   bool sq=t->sp_req;uint32_t sa=0x400000+t->sp_ra*8;bool ve=t->vblank_ev,re=t->raster_ev;
   t->clk=1;t->eval();t->reset=k<100;
   t->b0_vd=vr[va0];t->b1_vd=vr[0x800+va1];t->fg_vd=vr[0x1000+vf];t->pal_vd=pal[pa];uint64_t e;memcpy(&e,sp+8*la,8);t->sp_ld=e;
   if(ve)L=0;if(re){if(L<224)for(int i=0;i<52;i++)t->regs[i]=ln[L][i];L++;}
   t->fg_ok=t->b0_ok=t->b1_ok=t->sp_ok=0;
   if(b1){if(--b1==0&&q[who]){t->tile_rd=G(qa[who]);(who==0?t->fg_ok:who==1?t->b0_ok:t->b1_ok)=1;}}else for(int i=0;i<3;i++)if(q[i]){who=i;b1=lat;break;}
   if(b2){if(--b2==0&&sq){t->sp_rd=G(sa);t->sp_ok=1;}}else if(sq)b2=lat;
   if(t->ce_pix){if(fr==3&&!t->vb&&!t->hb){px.push_back(t->r);px.push_back(t->g);px.push_back(t->b);}if(t->dbg_words>maxw)maxw=t->dbg_words;if(t->vb&&!vbp)fr++;vbp=t->vb;}
  }
  printf("%s late %x words %d\n",v[a],t->late,maxw);
  f=fopen((string(v[a])+".out").c_str(),"wb");fwrite(px.data(),1,px.size(),f);fclose(f);delete t;
 }
 return 0;}
