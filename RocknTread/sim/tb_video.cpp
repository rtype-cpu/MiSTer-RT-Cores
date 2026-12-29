// Checks rtl/video.sv on its own.
//   tb_video rand <seed>          random memories against the model below
//   tb_video cap <dir> <frame> <romdir> <out.ppm>   a MAME capture (cap.lua) against MAME's picture
#include "Vvideo.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <map>
using namespace std;
typedef vector<uint8_t> B;
static B load(const string&p, size_t want){ B b; FILE*f=fopen(p.c_str(),"rb"); if(!f){fprintf(stderr,"missing %s\n",p.c_str());exit(2);} fseek(f,0,2);b.resize(ftell(f));rewind(f);if(fread(b.data(),1,b.size(),f)!=b.size())exit(2);fclose(f); size_t n=b.size(); if(want&&n<want){b.resize(want);for(size_t i=n;i<want;i++)b[i]=b[i%n];} return b;}
static uint16_t w16(const B&b,size_t i){return b[2*i]|b[2*i+1]<<8;}
B obj,pri,pal,fgv,bgv,rov,fgr,bgr,ror_,spr; uint16_t R[0x60]; // R: 0-15 scroll words, 16-39 rotation words
static uint32_t rgb(int i){uint16_t w=w16(pal,2*i);auto x=[](int c){return (c<<3)|(c>>2);};return x(w>>1&31)<<16|x(w>>6&31)<<8|x(w>>11&31);}
static uint8_t P(int i){return pri[2*i];}
static vector<uint32_t> model(int W,int H){
  vector<uint32_t> o(W*H); vector<uint16_t> s(W*H,0);
  for(int n=1022;n>=0;n--){ uint16_t w[8];for(int i=0;i<8;i++)w[i]=w16(obj,n*8+i); if(!(w[0]&4))continue;
    int tx=w[1]&255,ty=w[1]>>8,sw=min((w[3]&255)+1,256-tx),sh=min((w[3]>>8)+1,256-ty);
    int sx=(w[5]&0x3ff)-(w[5]&0x400),sy=(w[4]&0x1ff)-(w[4]&0x200),pg=(w[2]&0xfff)%(spr.size()>>16);
    for(int y=0;y<sh;y++)for(int x=0;x<sw;x++){int px=sx+x,py=sy+y;if(px<0||py<0||px>=W||py>=H)continue;
      int u=tx+((w[0]&1)?sw-1-x:x),v=ty+((w[0]&2)?sh-1-y:y); uint8_t p=spr[pg*65536+((v>>3)*32+(u>>3))*64+(v&7)*8+(u&7)]; if(p)s[py*W+px]=(w[0]&0xf0)<<8|(w[2]>>12)<<8|p;}}
  auto L=[&](const B&v,const B&r,int T,int C,int Rr,int x,int y)->int{int mx=(x/T)&(C-1),my=(y/T)&(Rr-1);int t=my*C+mx;int code=w16(v,2*t),c=w16(v,2*t+1)&15;uint8_t p=r[((size_t)code*T*T+(y%T)*T+x%T)%r.size()];return p?c<<8|p:0;};
  for(int y=0;y<H;y++)for(int x=0;x<W;x++){
    int f=L(fgv,fgr,8,64,64,(x+R[2])&0xffff,(y+R[5])&0xffff),b=L(bgv,bgr,16,256,16,(x+R[8]+R[10]+0x14)&0xffff,(y+R[11]+R[13])&0xffff),r=L(rov,ror_,16,128,128,(x+R[16]-0x400)&0xffff,(y+R[18]-0x400)&0xffff),sp=s[y*W+x];
    int i=(sp?0:0x1000)|(f?0:0x800)|0x400|(r?0:0x200)|0x100|(b?0:0x80)|(sp>>12<<3); int q=P(i),c=0;
    if(!(q&0x40))switch(q>>3&7){case 0:c=sp&0xfff;break;case 1:c=b?0x1000|b:0;break;case 2:c=r?0x2000|r:0;break;case 6:c=f?0x6000|f:0;}
    o[y*W+x]=rgb(c);} return o;}
struct Port{int st=0,t=0;};
int main(int c,char**v){
  bool cap=!strcmp(v[1],"cap"); int W=320,H=224; vector<uint32_t> want; bool flip=getenv("FLIP")!=0; map<int,uint16_t> sys;
  if(cap){ string d=v[2],f=v[3],r=v[4]; char n[16];sprintf(n,"/f%05d_",atoi(f.c_str())); string p=d+n;
    obj=load(p+"obj.bin",0);pri=load(p+"pri.bin",0);pal=load(p+"pal.bin",0);fgv=load(p+"fg.bin",0);bgv=load(p+"bg.bin",0);rov=load(p+"rot.bin",0);
    fgr=load(r+"/fg.bin",0x100000);bgr=load(r+"/bg.bin",0x200000);ror_=load(r+"/rot.bin",0x200000);spr=load(r+"/spr.bin",0x400000);
    FILE*q=fopen((p+"regs.txt").c_str(),"r");unsigned a,x;while(q&&fscanf(q,"%x %x",&a,&x)==2){if((a&~0x3f)==0xb40000&&(a&63)<32)R[(a&31)/2]=x;if((a&~0x3f)==0xb60000&&(a&63)<48)R[16+(a&63)/2]=x;if((a&~0x3f)==0xba0000)sys[(a&63)/2]=x;}
    if(sys.count(6))H=0x1000-(sys[6]&0xfff); if(sys.count(2))W=0x1000-(sys[2]&0xfff);
    char nm[64];sprintf(nm,"pix_%dx%d.raw",W,H); B raw=load(p+nm,0); want.resize(W*H);for(int i=0;i<W*H;i++)want[i]=(raw[4*i]|raw[4*i+1]<<8|raw[4*i+2]<<16);
  } else { srand(atoi(v[2])); auto rnd=[](size_t n){B b(n);for(auto&x:b)x=rand()>>5;return b;};
    obj=rnd(0x4000);pal=rnd(0x20000);fgv=rnd(0x4000);bgv=rnd(0x4000);rov=rnd(0x10000);fgr=rnd(0x100000);bgr=rnd(0x200000);ror_=rnd(0x200000);spr=rnd(0x400000);pri=B(0x40000);
    for(auto*q:{&fgr,&bgr,&ror_,&spr})for(size_t i=0;i<q->size();i++)if((i*2654435761u>>13)%3)(*q)[i]=0;
    for(int i=0;i<0x2000;i++){static const int l[]={0,8,16,0x34,0x40,0x0c,0x14,4};pri[2*i]=l[rand()%8];}
    for(int n=0;n<1024;n++){uint8_t*q=&obj[n*16]; if(n%16)q[0]&=~4; q[7]&=63;q[6]&=127; int y=rand()%300-60,x=rand()%420-80;q[8]=y;q[9]=y>>8;q[10]=x;q[11]=x>>8;}
    for(int i=0;i<40;i++)R[i]=rand(); want=model(W,H); }
  Verilated::commandArgs(c,v); Vvideo*t=new Vvideo; t->flip_osd=flip; t->hpos=0; if(getenv("SHORT"))t->shorter=atoi(getenv("SHORT")); t->reset=1;
  auto g8=[](const B&r,uint32_t a){uint64_t x=0;for(int i=7;i>=0;i--)x=x<<8|r[(a*8+i)%r.size()];return x;};
  vector<uint32_t> got; vector<pair<int,uint16_t>> wr; for(int i=0;i<16;i++)wr.push_back({i,R[i]}); for(int i=0;i<24;i++)wr.push_back({0x100|i,R[16+i]}); for(auto&s:sys)if(s.first<9)wr.push_back({0x200|s.first,s.second});
  int lat=atoi(getenv("LAT")?getenv("LAT"):"7"); int bt=0,who=-1; long hs0=0; int frames=0,vbp=0,maxw=0; int hper=0,lastl=0; bool phs=0;
  for(long k=0;k<48000000/59*6;k++){
    t->clk=0;t->eval();
    // synchronous memories: sample addresses before the edge
    int fa=t->fg_va,ba=t->bg_va,ra=t->rot_va,oa=t->obj_va,pa=t->pri_va,la=t->pal_va;
    bool fq=t->fg_req,bq=t->bg_req,rq=t->ro_req,sq=t->sp_req; uint32_t A[4]={t->fg_ra,t->bg_ra,t->ro_ra,t->sp_ra};
    t->clk=1;t->eval();
    t->fg_vd=w16(fgv,fa);t->bg_vd=w16(bgv,ba);t->rot_vd=w16(rov,ra);t->obj_vd=w16(obj,oa);t->pri_vd=pri[2*pa];t->pal_vd=w16(pal,2*la);
    t->fg_ok=t->bg_ok=t->ro_ok=t->sp_ok=0;
    if(who<0){ if(fq)who=0;else if(bq)who=1;else if(rq)who=2;else if(sq)who=3; bt=lat; }
    else if(--bt==0){ bool still=who==0?fq:who==1?bq:who==2?rq:sq; if(still){ uint64_t d=g8(who==0?fgr:who==1?bgr:who==2?ror_:spr,A[who]); if(who==3){t->sp_rd=d;t->sp_ok=1;}else{t->tile_rd=d;(who==0?t->fg_ok:who==1?t->bg_ok:t->ro_ok)=1;}} who=-1;
      bt=0; }
    t->reset=k<4; t->crtc_we=t->scr_we=t->rot_we=0;
    if(k>10&&k/2-5<(long)wr.size()&&(k&1)){auto&q=wr[k/2-5];t->reg_a=q.first&31;t->reg_d=q.second;(q.first&0x200?t->crtc_we:q.first&0x100?t->rot_we:t->scr_we)=1;}
    if(t->ce_pix){ if(t->vb&&!vbp){frames++; if(frames==5)break; } if(!t->vb&&vbp)got.clear(); vbp=t->vb; if(!t->vb&&!t->hb)got.push_back(t->r<<16|t->g<<8|t->b); if(frames==4&&t->dbg_words>maxw)maxw=t->dbg_words;}
    if(t->hs&&!phs){hper=k-hs0;hs0=k;} phs=t->hs;
  }
  int bad=0,first=-1; size_t N=W*H; if(got.size()!=N){printf("size %zu, want %zu\n",got.size(),N);bad=-1;}
  else for(size_t i=0;i<N;i++){uint32_t g=got[flip?N-1-i:i];if(g!=want[i]){if(first<0)first=i;bad++;}}
  printf("%s %s: %d of %zu differ (first x %d y %d) late=%x line=%d clk, most sprite words on a line %d\n",v[1],cap?v[3]:v[2],bad,N,first%W,first/W,t->late,hper,maxw);
  if(cap&&c>5&&got.size()==N){FILE*f=fopen(v[5],"wb");fprintf(f,"P6 %d %d 255\n",2*W,H);for(int y=0;y<H;y++)for(int s=0;s<2;s++)for(int x=0;x<W;x++){uint32_t p=s?want[y*W+x]:got[y*W+x];fputc(p>>16,f);fputc(p>>8,f);fputc(p,f);}fclose(f);
    auto m=model(W,H);int mb=0;for(size_t i=0;i<N;i++)mb+=m[i]!=got[i];printf("  model against the core: %d differ\n",mb);}
  return bad!=0;
}
