// tb <img> <game 0-2> <cap|-> <frames> [key=value]
//  With a capture: the processor is clocked as in MAME and RAM, port writes and every pk-th picture are compared.
//  real=1: the board's own timing (waits, interrupts, coin switch); ev=F events   ppm=N,F picture N to a file   s16=F sound 48 kHz
//  off=N ports of record n+N are used from picture n on
#include "Vboard.h"
#include "Vboard___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <map>
#include <array>
#include <string>
#include <vector>
typedef unsigned char u8; typedef std::vector<u8> V;
static V rd(const std::string&n){V v;FILE*f=fopen(n.c_str(),"rb");if(!f){printf("no %s\n",n.c_str());exit(1);}fseek(f,0,SEEK_END);v.resize(ftell(f));rewind(f);if(fread(v.data(),1,v.size(),f)!=v.size())exit(1);fclose(f);return v;}
int main(int c,char**v){
 std::map<std::string,std::string> o;for(int i=5;i<c;i++){std::string s=v[i];auto p=s.find('=');o[s.substr(0,p)]=s.substr(p+1);}
 auto gi=[&](const char*k,int d){return o.count(k)?atoi(o[k].c_str()):d;};
 long unm=0;std::map<int,long>um;V img=rd(v[1]);int game=atoi(v[2]);bool rot=game==2;FILE*fc=strcmp(v[3],"-")?fopen(v[3],"rb"):0;int frames=atoi(v[4]),off=gi("off",0),pk=gi("pk",0);
 const int W=8192,R=4+W+(rot?1536:0)+4;std::vector<V> q;V nx(R);auto need=[&](size_t k){while(fc&&q.size()<=k&&fread(nx.data(),1,R,fc)==(size_t)R)q.push_back(nx);return q.size()>k;};
 // only a window of records is kept
 size_t base=0;auto rec=[&](size_t n)->u8*{while(q.size()+base<=n){if(!fc||fread(nx.data(),1,R,fc)!=(size_t)R)return 0;q.push_back(nx);}while(n>base+16){q.erase(q.begin());base++;}return n<base?0:q[n-base].data();};
 int VX=rot?232:256,VY=rot?256:224,X0=rot?8:0;V pq(VX*VY*3);FILE*px=pk&&fc?fopen((std::string(v[3])+".pix").c_str(),"rb"):0;
 struct E{int f;std::string n;int v;};std::vector<E> ev;if(o.count("ev")){FILE*f=fopen(o["ev"].c_str(),"r");char b[64];int a,d;while(fscanf(f,"%d %63s %d",&a,b,&d)==3)ev.push_back({a,b,d});fclose(f);}
 bool real=gi("real",0);FILE*fs=o.count("s16")?fopen(o["s16"].c_str(),"wb"):0;FILE*fo=o.count("out")?fopen(o["out"].c_str(),"wb"):0;
 if(px)fseek(px,pq.size(),SEEK_SET);std::map<int,std::string> ppm;{std::string s=o["ppm"];size_t p=0;while(p<s.size()){size_t e=s.find(',',p);if(e==std::string::npos)e=s.size();int n=atoi(s.substr(p,e-p).c_str());ppm[n]=gi("pre",0)?"":(o.count("pdir")?o["pdir"]:".")+"/p"+std::to_string(n)+".ppm";p=e+1;}}
 auto*t=new Vboard;auto*r=t->rootp;t->game=game;t->sim=!real;t->reset=1;t->dsw=gi("dsw",rot?0:0x19);t->flip=gi("flip",0);t->h_adj=gi("ha",0);t->v_adj=gi("va",0);t->short_mode=gi("sh",0);t->overlay=gi("overlay",0);t->red_flash=gi("red",0);t->coin=t->service=t->test=t->start=t->fire=t->left=t->right=t->pause=0;t->fast_shot=gi("fast",0);t->sim_ce=t->sim_int=t->sim_int2=t->sim_vbl=0;
 long T=0;auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();T++;};
 for(size_t i=0;i<img.size();i++){t->dl_wr=1;t->dl_addr=i;t->dl_data=img[i];tick();}t->dl_wr=0;tick();r->board__DOT__cpu__DOT__AGE=gi("age",3);
 long nv=0,hmn=1<<30,hmx=0,vmn=1<<30,vmx=0;long waits=0,hp=0,vp=0,lh=0,lv=0;int ph=1,pv=1;double acc=0,sc=0;long ac=0;
 V pic,cur;int pvb=1;
 long tr=gi("trace",0),tr0=gi("tr0",0);long bc=0;auto bus=[&]{if(tr>0&&(t->dbg_rd||t->dbg_wr)){if(bc++>=tr0){tr--;printf("%ld %c%c %04x %02x\n",T,t->dbg_wr?'w':'r',t->dbg_io?'p':'m',t->dbg_a,t->dbg_wr?t->dbg_do:t->rootp->board__DOT__din);}}if((t->dbg_rd||t->dbg_wr)&&t->dbg_bad){unm++;um[t->dbg_a|(t->dbg_wr?1<<16:0)|(t->dbg_io?1<<17:0)]++;}};
 auto vid=[&]{ // after each clock
  if(fs){acc+=(short)t->audio;ac++;sc+=48000;if(sc>=40e6){sc-=40e6;short s=lrint(acc/ac);fwrite(&s,2,1,fs);acc=ac=0;}}
  if(t->ce_pix){if(!t->hblank&&!t->vblank){cur.push_back(t->rgb>>16);cur.push_back(t->rgb>>8);cur.push_back(t->rgb);}
   if(t->hsync&&!ph){hp=T-lh;lh=T;if(nv>2){hmn=std::min(hmn,hp);hmx=std::max(hmx,hp);}}ph=t->hsync;if(t->vsync&&!pv){vp=T-lv;lv=T;if(++nv>2){vmn=std::min(vmn,vp);vmx=std::max(vmx,vp);}}pv=t->vsync;
   if(t->vblank&&!pvb){pic.swap(cur);cur.clear();pvb=1;return true;}pvb=t->vblank;}return false;};
 auto save=[&](const std::string&n){FILE*p=fopen(n.c_str(),"wb");fprintf(p,"P6\n256 %d\n255\n",(int)pic.size()/768);fwrite(pic.data(),1,pic.size(),p);fclose(p);};
 int fd=gi("fdsw",-1);auto setports=[&](u8*p){ // MAME port values to switches
  if(rot){t->coin=p[0]>>5&1;int i=~p[1];t->fire=i&3;t->right=(i>>2&1)|(i>>4&1)<<1;t->left=(i>>3&1)|(i>>5&1)<<1;t->start=i>>6&3;t->dsw=p[2];t->test=p[3]&1;}
  else{t->dsw=(p[0]&31)|((p[1]>>4&1)^1)<<7;t->fire=(p[1]>>5&1)|(p[0]>>5&1)<<1;t->left=(p[1]>>6&1)|(p[0]>>6&1)<<1;t->right=(p[1]>>7&1)|(p[0]>>7&1)<<1;t->coin=p[1]&1;t->start=(p[1]>>2&1)|(p[1]>>1&1)<<1;t->test=p[1]>>3&1;t->fast_shot=p[2]>>1&1;}
  if(fd>=0)t->dsw=rot?fd:(t->dsw&128)|fd;};
 auto RAM=[&]{return (const u8*)&r->board__DOT__vram[0];};auto WR=[&]{return (const u8*)&r->board__DOT__wram[0];};
 if(real){
  for(int i=0;i<200;i++)tick();t->reset=0;size_t ei=0;int n=0,m=0,ov=0;long t3=0;std::map<int,long> cr;
  while(n<frames){tick();bus();
   if(vid()){if(ppm.count(n))save(ppm[n]);
    if(fo){u8 h[4]={0};fwrite(h,1,4,fo);fwrite(RAM(),1,W,fo);if(rot){fwrite(WR(),1,1536,fo);}unsigned p=t->dbg_ports;u8 k[4]={(u8)p,(u8)(p>>8),(u8)(p>>16),0};fwrite(k,1,4,fo);}
    n++;}
   // inputs change at one place of the raster, whatever the picture settings do to the blanking
   {int k=r->board__DOT__v==245;if(k&&!ov){m++;while(ei<ev.size()&&ev[ei].f<=m){auto&x=ev[ei++];auto b=[&](u8&g,int k){g=x.v?g|k:g&~k;};
     if(x.n=="coin")t->coin=x.v;if(x.n=="service")t->service=x.v;if(x.n=="test")t->test=x.v;if(x.n=="start1")b(t->start,1);if(x.n=="start2")b(t->start,2);
     if(x.n=="fire")b(t->fire,1);if(x.n=="fire2")b(t->fire,2);if(x.n=="left")b(t->left,1);if(x.n=="left2")b(t->left,2);if(x.n=="right")b(t->right,1);if(x.n=="right2")b(t->right,2);if(x.n=="dsw")t->dsw=x.v;if(x.n=="reset")t->reset=x.v;}}ov=k;}
  }
  printf("line %ld-%ld clocks, picture %ld-%ld clocks of 40 MHz\n",hmn,hmx,vmn,vmx);printf("%s game %d real timing, %d pictures: line %.3f kHz, picture %.3f Hz, %ld odd accesses\n",v[1],game,n,40e3/hp,40e6/vp,unm);
 }else{
  // MAME: 2048000 or 2000000 T states a second, 60 pictures; an event is seen from the first whole T state at or after its time on
  const double PER=(rot?2000000.0:2048000.0)/60;for(int i=0;i<40;i++)tick();
  struct Ev{double at;int k;int lag;};std::vector<Ev> pat;if(rot){pat={{0,0,0},{PER*6/262,1,2},{PER*70/262,1,2},{PER*134/262,1,2},{PER*198/262,1,2},{PER,3,1}};}else pat={{0,0,0},{PER*6/262,2,0},{PER/2,1,1},{PER,1,1}};
  long cyc=0;int fr=0;size_t pi=1;t->sim_vbl=1;t->reset=0;t->sim_ce=1;
  long bv=0,fv=-1,bw=0,fw=-1,bp=0,fp=-1,bx=0,fx=-1,nx_=0;int n=gi("first",0);bool pend=true,first=true;if(u8*p=rec(n))setports(p);int skip=gi("skip",0);
  while(true){
   double at=fr*PER+(pi<pat.size()?pat[pi].at:PER);long tgt=(long)floor(at+(rot?-1e-6:1e-6))-(pi<pat.size()?pat[pi].lag:0);
   while(cyc<tgt){t->clk=0;t->eval();bus();t->clk=1;t->eval();cyc++;t->sim_int=t->sim_int2=0;T++;}
   if(pi<pat.size()){int k=pat[pi++].k;if(k==1)t->sim_int=1;if(k==2)t->sim_vbl=0;if(k==3)t->sim_int2=1;continue;}
   // a new picture starts; let the running instruction end, then compare
   fr++;pi=1;{bool g=n>=gi("dbg0",1<<30)&&n<gi("dbg1",0);r->board__DOT__cpu__DOT__DBG=g;if(g)printf("-- %d\n",n);}if(!rot)t->sim_vbl=1;
   t->clk=0;t->eval();while(!t->dbg_ib){bus();t->clk=1;t->eval();cyc++;t->sim_int=t->sim_int2=0;t->clk=0;t->eval();}
   if(skip>0){skip--;continue;}
   u8*p=rec(n);if(!p||n>=frames)break;
   if(memcmp(p+4,RAM(),W)){bv++;if(fv<0){fv=n;int k=0;for(int i=0;i<W&&k<8;i++)if(p[4+i]!=RAM()[i]){printf("ram %d: %04x mame %02x core %02x\n",n,(rot?0x8000:0x2000)+i,p[4+i],RAM()[i]);k++;}}}
   if(rot&&memcmp(p+4+W,WR(),1536)){bw++;if(fw<0){fw=n;int k=0;for(int i=0;i<1536&&k<8;i++)if(p[4+W+i]!=WR()[i]){printf("work %d: %04x mame %02x core %02x\n",n,i<1024?0x7000+i:0xa000+i-1024,p[4+W+i],WR()[i]);k++;}}}
   unsigned po=t->dbg_ports;u8*w=p+R-4;if((u8)po!=w[0]||(u8)(po>>8)!=w[1]||(rot&&(u8)(po>>16)!=w[2])){bp++;if(fp<0){fp=n;printf("ports %d: mame %02x %02x %02x core %06x\n",n,w[0],w[1],w[2],po);}}
   bool pn=px&&(n+1)%pk==0;if(pn||ppm.count(n)){bool sint=t->sim_int,si2=t->sim_int2;t->sim_ce=0;t->sim_int=0;int k=0;while(k<2){t->clk=0;t->eval();t->clk=1;t->eval();if(sint){t->sim_int=0;}t->sim_int2=0;T++;if(vid())k++;}t->sim_ce=1;(void)si2;
    if(sint){t->sim_int=1;} if(ppm.count(n))save(ppm[n]);
    if(pn&&fread(pq.data(),1,pq.size(),px)==pq.size()){nx_++;int d=0;int H=pic.size()/768;int d0=-1;const int Y0=rot?8:0;for(int y=0;y<VY&&y<H;y++)for(int x=0;x<VX;x++){int a=(y*256+x+X0)*3,b=((y+Y0)*VX+x)*3;if(pic[a]!=pq[b+2]||pic[a+1]!=pq[b+1]||pic[a+2]!=pq[b]){d++;if(d0<0)d0=y<<8|x;}}if(d){bx++;if(fx<0){fx=n;printf("picture %d: %d dots differ, first x %d y %d\n",n,d,d0&255,d0>>8);}}}}
   if(u8*u=rec(n+off))setports(u);n++;
   if(o.count("pokes")){ // the same writes as the capture's wXXXX events
    static std::vector<std::array<int,3>> P;static bool rdp=false;if(!rdp){rdp=true;FILE*f=fopen(o["pokes"].c_str(),"r");char b[99];while(f&&fgets(b,99,f)){int x,y,z;if(sscanf(b,"%d w%x %d",&x,&y,&z)==3)P.push_back({x,y,z});}if(f)fclose(f);printf("%d writes given to both sides\n",(int)P.size());}
    for(auto&e:P)if(e[0]+1==n){if(rot)r->board__DOT__wram[e[1]&0x3ff]=e[2];else r->board__DOT__vram[e[1]&0x1fff]=e[2];}
    static int old[7]={-1,-1,-1,-1,-1,-1,-1};const u8*w=rot?WR():RAM();int q[7];if(rot){int z[7]={w[4],w[5],w[12],w[7]<<8|w[6],w[9]<<8|w[8],t->award,0};memcpy(q,z,sizeof q);}else{int z[7]={w[0x1ff],w[0x2ff],w[0xeb],w[0xf9]<<8|w[0xf8],w[0xfd]<<8|w[0xfc],0,0};memcpy(q,z,sizeof q);}
    if(q[0]!=old[0]||q[1]!=old[1]||q[2]!=old[2]||q[5]!=old[5])printf("  picture %d: lives %x/%x credits %02x score %04x/%04x prize %d\n",n,q[0],q[1],q[2],q[3],q[4],q[5]);memcpy(old,q,sizeof q);}
   if(rot&&n==gi("lvat",-1))r->board__DOT__wram[4]=1;
   if(n==gi("pokeat",-1)){int lo=gi("lo",0),hi=gi("hi",0);if(rot){r->board__DOT__wram[6]=lo;r->board__DOT__wram[7]=hi;}else{r->board__DOT__vram[0xf8]=lo;r->board__DOT__vram[0xf9]=hi;}}
   if(rot&&o.count("pokeat")){static int ol=-1,oc=-1,oa=-1;int l=WR()[4],c2=WR()[12],a=t->award;if(l!=ol||c2!=oc||a!=oa)printf("  picture %d: lives %02x credits %02x prize output %d score %02x%02x\n",n,l,c2,a,WR()[7],WR()[6]);ol=l;oc=c2;oa=a;}
  }
  printf("%s %d pictures: RAM differs in %ld (first %ld), work RAM %ld (%ld), ports %ld (%ld), dots %ld of %ld (%ld), odd accesses %ld\n",v[3],n,bv,fv,bw,fw,bp,fp,bx,nx_,fx,unm);
 }
 int k=0;for(auto&x:um){printf(" %05x:%ld",x.first,x.second);if(++k>12)break;}if(k)puts("");
 if(fs)fclose(fs);if(fo)fclose(fo);return 0;}
