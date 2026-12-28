// Future Flash core testbench: runs frames, applies an input script, dumps state.
#include "Vtb_top.h"
#include "Vtb_top___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <string>
#include <map>
#include <set>
typedef unsigned char u8;
#ifdef FAST
#define CLKHZ 16668000.0
#else
#define CLKHZ 33336000.0
#endif
struct Ev{int fr; std::string k; int v;};
int main(int argc,char**argv){
  int frames=600,dvram=0,from=0; const char*out="out",*script=0,*inf=0,*rom="ff.bin"; int mame=0; std::set<int> shots; int dsw=0xff; bool wav=false,trace=false,hash=false; int flipon=0;
  for(int i=1;i<argc;i++){ std::string a=argv[i];
    if(a=="-n")frames=atoi(argv[++i]); else if(a=="-o")out=argv[++i]; else if(a=="-s")script=argv[++i]; else if(a=="-mame")mame=1;
    else if(a=="-v")dvram=atoi(argv[++i]); else if(a=="-from")from=atoi(argv[++i]); else if(a=="-rom")rom=argv[++i]; else if(a=="-dsw")dsw=strtol(argv[++i],0,16); else if(a=="-wav")wav=true; else if(a=="-io")trace=true; else if(a=="-in")inf=argv[++i]; else if(a=="-hash")hash=true; else if(a=="-flip")flipon=1;
    else if(a=="-shot"){char*p=strtok(argv[++i],",");while(p){shots.insert(atoi(p));p=strtok(0,",");}} }
  std::multimap<int,Ev> evs; if(script){FILE*f=fopen(script,"r");char k[32];int fr,v;while(fscanf(f,"%d %31s %i",&fr,k,&v)==3){if(!strcmp(k,"sw"))fr++;evs.insert({fr,{fr,k,v}});} /* MAME shows a switch one frame after the script sets it */fclose(f);}
  auto*t=new Vtb_top; auto*r=t->rootp;
  t->mame_mode=mame; t->reset=1; t->clk=0; t->dsw=dsw; t->sw=0xff; t->tb_add=0; t->flip_opt=flipon;
  std::vector<u8> R(0x10000); FILE*f=fopen(rom,"rb"); if(!f||fread(R.data(),1,0x10000,f)!=0x10000){puts("rom?");return 1;} fclose(f);
  auto tick=[&]{t->clk=1;t->eval();t->clk=0;t->eval();};
  for(int a=0;a<0x7800;a++){t->rom_we=1;t->rom_addr=a;t->rom_data=R[a<0x4000?a:a+0x8000];tick();} t->rom_we=0;
    {auto g=evs.equal_range(0);for(auto e=g.first;e!=g.second;++e)if(e->second.k=="dsw")t->dsw=e->second.v;else if(e->second.k=="boot")t->sw=e->second.v;else if(e->second.k=="flip")t->flip_opt=e->second.v;} for(int i=0;i<200;i++)tick(); t->reset=0;
  std::string o=out; FILE*fr=fopen((o+".ram").c_str(),"wb"),*fv=dvram?fopen((o+".vram").c_str(),"wb"):0,*fi=trace?fopen((o+".io").c_str(),"w"):0,*fw=wav?fopen((o+".pcm").c_str(),"wb"):0;
  std::vector<u8> pic(256*224*3); int n=0; long clk=0; bool pv=false; int lasthx=0; long hsync_n=0; long acc=0,an=0; double ap=0;
  std::vector<u8> IN; size_t ip=0; int prw=0; long inbad=0; if(inf){FILE*g=fopen(inf,"rb"); if(!g){puts("in?");return 1;} int c; while((c=fgetc(g))!=EOF)IN.push_back(c); fclose(g);}
  bool piow=false; int pvb=0; int bx=0,by=0,lx=0,ly=0; bool prd22=false,prd23=false; /* MAME ball: counts also while the game is not listening */
  FILE*fh=hash?fopen((o+".hash").c_str(),"w"):0; std::vector<u8> fs; bool pfv=false; long syn=0;
  while(n<frames){
    bool cp=t->ce_pix; tick(); clk++;
    if(fh){ // picture after the Flip Screen stage: hash of its pixels in order and in reverse order
      if(cp&&!t->fhb&&!t->fvb)fs.push_back(t->frgb); if(cp)syn=syn*31+(t->fhs|t->fvs<<1|t->fhb<<2|t->fvb<<3);
      if(t->fvb&&!pfv){unsigned long long a=14695981039346656037ull,b=a; for(size_t i=0;i<fs.size();i++){a=(a^fs[i])*1099511628211ull;b=(b^fs[fs.size()-1-i])*1099511628211ull;}
        fprintf(fh,"%d %zu %016llx %016llx %016lx\n",n,fs.size(),a,b,(unsigned long)syn); fs.clear();} pfv=t->fvb; }
    if(inf){ // the n-th read of a control port gets the value MAME's program got at its n-th read
      int w=t->rd21?1:t->rd22?2:t->rd23?3:0;
      if(w&&!prw){ if(ip+1<IN.size()){ if(IN[ip]!=w)inbad++; int v=IN[ip+1]; ip+=2;
          if(w==1)t->sw=v; else if(w==2){r->tb_top__DOT__core__DOT__tdx=v&1;r->tb_top__DOT__core__DOT__tdy=v>>1&1;} else {r->tb_top__DOT__core__DOT__tcx=v&15;r->tb_top__DOT__core__DOT__tcy=v>>4;} } }
      if(w==3){r->tb_top__DOT__core__DOT__tcx=IN[ip-1]&15;r->tb_top__DOT__core__DOT__tcy=IN[ip-1]>>4;} prw=w; t->eval(); }
    else if(mame){ bool r22=t->rd22,r23=t->rd23; auto cl=[](int v){return v>15?15:v<-15?-15:v;};
      if(r22&&!prd22){ auto df=[](int a,int&p){a&=63;int d=a-p;p=a;return d>32?d-64:d<-32?d+64:d;}; static int qx=0,qy=0; lx=(signed char)(lx+df(bx,qx));ly=(signed char)(ly+df(by,qy)); } if(prd23&&!r23){lx-=cl(lx);ly-=cl(ly);} prd22=r22;prd23=r23;
      r->tb_top__DOT__core__DOT__tdx=lx<0; r->tb_top__DOT__core__DOT__tdy=ly>0; r->tb_top__DOT__core__DOT__tcx=abs(cl(lx)); r->tb_top__DOT__core__DOT__tcy=abs(cl(ly)); }
    if(t->ce_pix && !t->hblank && !t->vblank){int x=t->px,y=t->py; u8 c=t->rgb; u8 R3=c>>5,G=(c>>2)&7,B=c&3; int i=(y*256+x)*3; pic[i]=(R3<<5)|(R3<<2)|(R3>>1); pic[i+1]=(G<<5)|(G<<2)|(G>>1); pic[i+2]=B*0x55;}
    if(fw){acc+=t->audio;an++;ap+=48000.0/CLKHZ;if(ap>=1){ap-=1;short s=(short)(acc*300/an);fwrite(&s,2,1,fw);acc=an=0;}}
    if(fi){bool w=t->iow; if(w&&!piow&&n>=from)fprintf(fi,"%d %.3f l%d W%02X=%02X\n",n,clk*(16668000.0/CLKHZ)/1080,t->line,t->ioa,t->iod); piow=w;}
    t->tb_add=0;
    int vb=t->line>=224&&t->line<274?1:0;
    if(vb&&!pvb){ n++;
      fwrite(&r->tb_top__DOT__core__DOT__ram__DOT__mem[0],1,1024,fr);
      if(dvram&&n%dvram==0){auto&a=r->tb_top__DOT__core__DOT__vs0__DOT__mem;auto&b=r->tb_top__DOT__core__DOT__vs1__DOT__mem;auto&c=r->tb_top__DOT__core__DOT__vf0__DOT__mem;auto&d=r->tb_top__DOT__core__DOT__vf1__DOT__mem;
        static u8 V[65536];for(int i=0;i<16384;i++){V[2*i]=a[i];V[2*i+1]=b[i];V[32768+2*i]=c[i];V[32769+2*i]=d[i];}fwrite(V,1,65536,fv);}
      if(mame&&shots.count(n)){auto&a=r->tb_top__DOT__core__DOT__vs0__DOT__mem;auto&b=r->tb_top__DOT__core__DOT__vs1__DOT__mem;auto&c=r->tb_top__DOT__core__DOT__vf0__DOT__mem;auto&d=r->tb_top__DOT__core__DOT__vf1__DOT__mem;
        static u8 V[65536+34];for(int i=0;i<16384;i++){V[2*i]=a[i];V[2*i+1]=b[i];V[32768+2*i]=c[i];V[32769+2*i]=d[i];}
        for(int i=0;i<32;i++)V[65536+i]=r->tb_top__DOT__core__DOT__pal[i]; V[65568]=r->tb_top__DOT__core__DOT__ctl1; V[65569]=r->tb_top__DOT__core__DOT__ctl2;
        char q[256];sprintf(q,"%s_%05d.svr",out,n);FILE*p=fopen(q,"wb");fwrite(V,1,sizeof V,p);fclose(p);} /* state at the end of the picture: MAME draws the whole picture from it */
      auto g=evs.equal_range(n); for(auto e=g.first;e!=g.second;++e){auto&k=e->second.k;int v=e->second.v;
        if(k=="sw"){if(!inf)t->sw=v; /* with -in the file alone gives the switches: a change in the middle of a read would come one read early */} else if(k=="dsw")t->dsw=v; else if(k=="flip")t->flip_opt=v; else if(mame&&k=="x")bx+=v; else if(mame&&k=="y")by+=v; else if(k=="x"||k=="y"||k=="x2"||k=="y2"){t->tb_dx=k[0]=='x'?v&0x3ff:0;t->tb_dy=k[0]=='y'?v&0x3ff:0;t->tb_add=k.size()>1?2:(t->sel?2:1);tick();clk++;t->tb_add=0;}
        else if(k=="poke")r->tb_top__DOT__core__DOT__ram__DOT__mem[(v>>8)&1023]=v&255; /* addr*256+data, core only */ else if(k=="reset")t->reset=v; }
    }
    if(!vb&&pvb==1){}
    if(t->vblank&&!pv&&1){ if(shots.count(n)){char b[256];sprintf(b,"%s_%05d.ppm",out,n);FILE*p=fopen(b,"wb");fprintf(p,"P6 256 224 255\n");fwrite(pic.data(),1,pic.size(),p);fclose(p);} }
    pv=t->vblank; pvb=vb;
  }
  fclose(fr); if(fh)fclose(fh); if(fv)fclose(fv); if(fi)fclose(fi); if(fw)fclose(fw); if(inf)printf("control reads used %zu of %zu, wrong port %ld\n",ip/2,IN.size()/2,inbad); printf("done %d frames, %ld clk/frame\n",n,clk/n); return 0; }
