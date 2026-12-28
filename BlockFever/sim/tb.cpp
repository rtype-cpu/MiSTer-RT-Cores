// tb <img> <cap|-> <frames> [key=value]   compares the core with a MAME capture, picture by picture
//   off=N  knobs of record n+N are used from picture n on       pk=N  capture has every N-th picture's dots
//   ppm=N,F  picture N to a file    s16=F  sound, 48 kHz        ev=F  events instead of captured inputs
//   flip up overlay slow = module inputs                        out=F own capture, same format
#include "Vblockfever.h"
#include "Vblockfever___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <map>
#include <vector>
typedef unsigned char u8; typedef std::vector<u8> V;
static V rd(const std::string&n){V v;FILE*f=fopen(n.c_str(),"rb");if(!f){printf("no %s\n",n.c_str());exit(1);}fseek(f,0,SEEK_END);v.resize(ftell(f));rewind(f);if(fread(v.data(),1,v.size(),f)!=v.size())exit(1);fclose(f);return v;}
int main(int c,char**v){
 std::map<std::string,std::string> o; for(int i=4;i<c;i++){std::string s=v[i];auto p=s.find('=');o[s.substr(0,p)]=s.substr(p+1);}
 auto gi=[&](const char*k,int d){return o.count(k)?atoi(o[k].c_str()):d;};
 const int R=1040; V img=rd(v[1]),cap; bool hc=strcmp(v[2],"-"); if(hc)cap=rd(v[2]); int frames=atoi(v[3]),cn=cap.size()/R,off=gi("off",1),pk=gi("pk",0);
 FILE*px=pk?fopen((std::string(v[2])+".pix").c_str(),"rb"):0; V pq(49152);if(px)fseek(px,49152,SEEK_SET);
 struct E{int f;std::string n;int v;}; std::vector<E> ev; if(o.count("ev")){FILE*f=fopen(o["ev"].c_str(),"r");char b[64];int a,d;while(fscanf(f,"%d %63s %d",&a,b,&d)==3)ev.push_back({a,b,d});fclose(f);}
 FILE*fo=o.count("out")?fopen(o["out"].c_str(),"wb"):0,*fs=o.count("s16")?fopen(o["s16"].c_str(),"wb"):0;
 int ppmn=-1;std::string ppmf;if(o.count("ppm")){ppmn=atoi(o["ppm"].c_str());ppmf=o["ppm"].substr(o["ppm"].find(',')+1);}
 auto*t=new Vblockfever;auto*r=t->rootp;
 u8 in[5]={0xef,0xff,0x7f,0x7f,0xff};
 auto app=[&]{t->serve_n=(in[0]&1)|(in[1]&1)<<1;t->start_n=in[0]>>1&3;t->coin_n=in[0]>>3&1;t->game_n=in[0]>>4&7;t->adc1=in[2];t->adc2=in[3];t->dsw=in[4];};
 app();t->flip=gi("flip",0);t->p2_upright=gi("up",0);t->overlay=gi("overlay",0);t->slow_line=gi("slow",0);t->pause=0;t->reset=1;
 long T=0;auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();T++;};
 for(size_t i=0;i<img.size();i++){t->dl_wr=1;t->dl_addr=i;t->dl_data=img[i];tick();}t->dl_wr=0;
 while(!t->frame)tick();                          // MAME starts at the start of vertical blanking
 t->reset=0;
 int n=0;long bv=0,fv=-1,br=0,fr=-1,bp=0,fpp=-1,bx=0,fx=-1,nx=0,unm=0,lowy=0;std::map<int,long>um;V pix,pic;
 long lh=0,lv=0,hp=0,vp=0;int ph=1,pv=1,pvb=1;long acc=0,ac=0;double sc=0,HZ=
#ifdef SIM_FAST
 24.576e6
#else
 49.152e6
#endif
 ;size_t ei=0;long lim=0;int skip=gi("skip",0);
 while(n<frames){
  tick();if(++lim>3000000){puts("no pictures");return 1;}
  if(t->dbg_rd|t->dbg_wr){int a=t->dbg_a;bool w=t->dbg_wr;bool ok=!t->dbg_io&&(w?0:a<0x1000);ok|=!t->dbg_io&&((a>=0x1000&&a<0x1200)||(a>=0x2000&&a<0x2200)||(w?a>=0x8000&&a<0x8004:a>=0x8004&&a<0x8008));if(!ok){unm++;um[a|w<<16|t->dbg_io<<17]++;}
   if(w&&a==0x8003&&(t->dbg_do&15)>11&&t->dbg_do!=255)lowy++;}
  if(fs){acc+=(short)t->audio;ac++;sc+=48000;if(sc>=HZ){sc-=HZ;short s=acc/ac;fwrite(&s,2,1,fs);acc=ac=0;}}
  if(t->ce_pix){if(!t->hblank&&!t->vblank){pix.push_back(t->rgb>>16);pix.push_back(t->rgb>>8);pix.push_back(t->rgb);}
   if(t->hsync&&!ph){hp=T-lh;lh=T;}ph=t->hsync;if(t->vsync&&!pv){vp=T-lv;lv=T;}pv=t->vsync;
   if(t->vblank&&!pvb){pic.swap(pix);pix.clear();
    int k=skip>0?-1:n-1;
    if(k==ppmn){FILE*p=fopen(ppmf.c_str(),"wb");fprintf(p,"P6\n256 %d\n255\n",(int)pic.size()/768);fwrite(pic.data(),1,pic.size(),p);fclose(p);}
    k+=gi("po",1);if(px&&k>0&&k%pk==0&&fread(pq.data(),1,49152,px)==49152){nx++;int d=0,d0=-1;for(int i=0;i<49152;i++)if((pic[i*3]>127)!=(pq[i]>127)){d++;if(d0<0)d0=i;}if(d){bx++;if(fx<0){fx=k;printf("picture %d: %d dots differ, first x %d y %d\n",k,d,d0&255,d0>>8);}}}
   }pvb=t->vblank;}
  if(t->frame&&skip>0){skip--;lim=0;}
  else if(t->frame){lim=0;
   const u8*ram=(const u8*)&r->blockfever__DOT__ram[0],*vr=(const u8*)&r->blockfever__DOT__vram[0];unsigned po=t->dbg_ports;
   if(fo){u8 h[16]={in[0],in[1],in[2],in[3],in[4],0,0,0,(u8)po,(u8)(po>>8),(u8)(po>>16),(u8)(po>>24)};fwrite(h,1,16,fo);fwrite(ram,1,512,fo);fwrite(vr,1,512,fo);}
   if(n<cn){const u8*q=&cap[(size_t)n*R];if(memcmp(q+528,vr,512)){bv++;if(fv<0)fv=n;}
    int d=0;for(int i=0;i<512;i++)if(q[16+i]!=ram[i]&&!(i>=0x1e0)){d++;if(fr<0&&d<9)printf("ram %d: %04x mame %02x core %02x\n",n,0x1000+i,q[16+i],ram[i]);}if(d){br++;if(fr<0)fr=n;}
    if((q[8]&15)!=(po&15)||(q[9]&7)!=(po>>8&7)||q[10]!=(po>>16&255)||q[11]!=(po>>24)){bp++;if(fpp<0){fpp=n;printf("ports %d: mame %02x %02x %02x %02x core %08x\n",n,q[8],q[9],q[10],q[11],po);}}}
   if(o.count("ev")){while(ei<ev.size()&&ev[ei].f<=n){auto&x=ev[ei++];auto b=[&](int i,int k){in[i]=x.v?in[i]&~k:in[i]|k;};
     if(x.n=="serve1")b(0,1);if(x.n=="serve2")b(1,1);if(x.n=="start1")b(0,2);if(x.n=="start2")b(0,4);if(x.n=="coin")b(0,8);if(x.n=="game")in[0]=(in[0]&0x8f)|x.v;if(x.n=="p1")in[2]=~x.v;if(x.n=="p2")in[3]=~x.v;if(x.n=="dsw")in[4]=x.v;}}
   else{int m=n+off;if(n<cn)memcpy(in,&cap[(size_t)n*R],5);if(m<cn)memcpy(in+2,&cap[(size_t)m*R+2],2);}
   app();n++;}
 }
 printf("%s %d of %d: VRAM differs in %ld (first %ld), RAM %ld (%ld), ports %ld (%ld), dots %ld of %ld (%ld) | line %.3f kHz picture %.3f Hz | unmapped %ld, odd ball y %ld\n",v[2],n,cn,bv,fv,br,fr,bp,fpp,bx,nx,fx,HZ/hp/1000,HZ/vp,unm,lowy);
 int k=0;for(auto&x:um){printf(" %05x:%ld",x.first,x.second);if(++k>12)break;}if(k)puts("");
 if(fo)fclose(fo);if(fs)fclose(fs);return bv||br||bp||bx;}
