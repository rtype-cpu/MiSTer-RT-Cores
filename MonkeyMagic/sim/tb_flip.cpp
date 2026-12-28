// tb_flip <img> <cap> <frames> <flip> <pictures> <log>: inputs from a capture; every picture (1 byte a dot) and every
//   write to picture memory, ball and flip/colour port with picture number and line
// tb_flip <img> bot <game frames> <pauses> <seed> <log>: a bot plays, inputs change by the program's own frame count (calls
//   of its wait for the picture, 01F7/01FC); all writes of each game frame are hashed; pauses at random moments
#include "Vmmagic.h"
#include "Vmmagic___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <string>
typedef unsigned char u8; typedef std::vector<u8> V;
static V rd(const char*n){V v;FILE*f=fopen(n,"rb");if(!f){printf("no %s\n",n);exit(1);}fseek(f,0,SEEK_END);v.resize(ftell(f));rewind(f);if(fread(v.data(),1,v.size(),f)!=v.size())exit(1);fclose(f);return v;}
int main(int c,char**v){
 V img=rd(v[1]);auto*t=new Vmmagic;auto*r=t->rootp;long T=0;auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();T++;};
 u8 in[5]={0xff,0xff,0x80,0x80,0xff};auto app=[&]{t->serve_n=(in[0]&1)|(in[1]&1)<<1;t->start_n=in[0]>>1&3;t->coin_n=in[0]>>3&1;t->adc1=in[2];t->adc2=in[3];t->dsw=in[4];};
 bool bot=!strcmp(v[2],"bot");app();t->reset=1;t->flip=bot?0:atoi(v[4]);
 for(size_t i=0;i<img.size();i++){t->dl_wr=1;t->dl_addr=i;t->dl_data=img[i];tick();}t->dl_wr=0;while(!t->frame)tick();t->reset=0;
 int frames=atoi(v[3]);FILE*fl=fopen(v[6],"w");long F=T;
 if(!bot){V cap=rd(v[2]);FILE*fp=fopen(v[5],"wb");V pix;int n=0,pn=0;int pvb=1;const int R=1040;
  while(n<frames){tick();
   if(t->dbg_wr){int a=t->dbg_a;int l=(192+(T-F)/1536)%264;if(t->dbg_io?(a&255)==0x80:(a>>9==0x18||a==0x8002||a==0x8003))fprintf(fl,"%d %d %04x %02x\n",pn,l,t->dbg_io?0x80:a,t->dbg_do);}
   if(t->ce_pix){if(!t->hblank&&!t->vblank)pix.push_back((t->rgb>>23&1)|(t->rgb>>15&1)<<1|(t->rgb>>7&1)<<2);
    if(t->vblank&&!pvb){if(pix.size()==49152){fwrite(pix.data(),1,49152,fp);}else{printf("picture %d has %zu dots\n",pn,pix.size());pix.resize(49152);fwrite(pix.data(),1,49152,fp);}pn++;pix.clear();}pvb=t->vblank;}
   if(t->frame){F=T;memcpy(in,&cap[(size_t)n*R],5);if((size_t)(n+2)*R<=cap.size())memcpy(in+2,&cap[(size_t)(n+1)*R+2],2);app();n++;}}
  fclose(fp);printf("flip %s: %d pictures\n",v[4],pn);fclose(fl);return 0;}
 int np=atoi(v[4]);srand(atoi(v[5]));int g=0,pics=0,done=0;unsigned h=2166136261u;long left=0,lost=0,wr=0,snd=0;int cr=0,rel=0,lastpc=0;
 const u8*ram=(const u8*)&r->mmagic__DOT__ram[0];
 // pauses spread over the game frames 130 .. end, at a random clock of that frame's work or wait
 std::vector<long> at;for(int i=0;i<np;i++)at.push_back(130+(long)i*(frames-140)/(np?np:1)+rand()%((frames-140)/(np?np:1)));
 long wait=-1;const long PIC=384*4*264;
 while(g<frames){
  if(left>0){t->pause=1;if(--left==0){t->pause=0;}}
  else if(wait>=0&&wait--==0){left=1+(long)(rand()/(double)RAND_MAX*3*PIC);lost+=left;done++;t->pause=1;}
  tick();if(t->frame){pics++;if(rel>=50&&g<62&&++cr==20){in[0]&=~2;app();}   // the screen with a credit does not use that wait: start by time
if(getenv("DBG")&&pics%20==0){fprintf(stderr,"pic %d g %d rel %d credits %02x lives %02x pc %04x\n",pics,g,rel,ram[10],ram[0x159],lastpc);if(pics>=atoi(getenv("DBG")))exit(0);}}
  if(t->dbg_wr){wr++;unsigned x=t->dbg_a|t->dbg_io<<16|t->dbg_do<<20;for(int k=0;k<4;k++){h=(h^(x>>k*8&255))*16777619u;}if(t->dbg_io&&(t->dbg_a&255)==0x81&&!(t->dbg_do&128))snd++;}
  bool rdnow=t->dbg_rd&&t->dbg_m1;if(rdnow)lastpc=t->dbg_a;
  if(rdnow&&t->dbg_a==0x0428&&++rel==50){in[0]|=8;app();}           // the title waits here until the coin button is let go
  if(rdnow&&(t->dbg_a==0x01f7||t->dbg_a==0x01fc)){
   fprintf(fl,"%d %08x\n",g,h);g++;
   in[0]=0xff;in[1]=0xff;if(g>=60&&rel<50)in[0]&=~8;if(cr>=20&&g<70)in[0]&=~2;if(g>130&&g%90<12){in[0]&=~1;in[1]&=~1;}
   int x=ram[0x161]-0x12+((g/97)%7-3)*4;if(x<0)x=0;if(x>255)x=255;in[2]=in[3]=x;app();
   if(done+(wait>=0)<np&&g>=at[done])wait=rand()%PIC;}
 }
 printf("%d game frames in %d pictures, %d pauses, %.1f pictures paused, %ld writes, %ld sounds, score %02x%02x%02x, last hash %08x\n",g,pics,done,lost/(double)PIC,wr,snd,ram[5],ram[4],ram[3],h);fclose(fl);}
