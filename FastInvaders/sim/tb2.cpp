// tb2 <rom> <game frames> [v8275=1] [flip=1] [smooth=1] [rate50=1] [hpos=n] [vpos=menu index] [narrow=1] [spd=n] [dip=hex] [ev=file] [snap=a,b,c-d/step] [out=dir] [log=file] [wav=file] [pause=seed] [rc=presses] [seed=n] [lp=seconds]
// The whole core behind the MiSTer framework at 48 MHz. Every shown picture must be one whole picture of the board, never an older one
// than the last; sync, blanking and rates are measured from the outputs.
#include "Vfastinv.h"
#include "Vfastinv___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include <string>
#include <vector>
#include <set>
#include <map>
using namespace std;
static Vfastinv t;
#define R t.rootp
#define T(x) R->fastinv__DOT__##x
#define M(x) R->fastinv__DOT__machine__DOT__##x
struct Ev{ long f; string n; int v; };
struct St{ long mn=1L<<60,mx=0,n=0; double s=0; void add(long x){if(x<mn)mn=x;if(x>mx)mx=x;n++;s+=x;} };
static long evt=-1; static int credit=0,creditup=0,ccp=0,occ=0,ffl=0; static long unstable=0,sampled=0; static unsigned char crt[266][640], pic[266][640], shown[266][640];
int main(int c,char**v){ setvbuf(stdout,0,_IOLBF,0);
 string rom=v[1]; long N=atol(v[2]); map<string,string> o; for(int i=3;i<c;i++){string s=v[i];size_t p=s.find('=');o[s.substr(0,p)]=s.substr(p+1);}
 auto I=[&](const char*k,int d){return o.count(k)?(int)strtol(o[k].c_str(),0,!strcmp(k,"dip")?16:10):d;};
 vector<Ev> ev; if(o.count("ev")){FILE*f=fopen(o["ev"].c_str(),"r"); if(!f){puts("no event file");return 1;} char l[256],n[64],a[64];long q;while(fgets(l,256,f)){ if(sscanf(l,"%ld %63s %63s",&q,n,a)==3){ if(!strcmp(n,"tap")){ev.push_back({q,a,1});ev.push_back({q+6,a,0});}else ev.push_back({q,n,(int)strtol(a,0,!strcmp(n,"dip")?16:10)}); } }fclose(f);}
 set<long> snap; if(o.count("snap")){ char*s=strdup(o["snap"].c_str()); for(char*p=strtok(s,",");p;p=strtok(0,",")){long a,b,st=1;int k=sscanf(p,"%ld-%ld/%ld",&a,&b,&st);if(k==1)b=a;for(long i=a;i<=b;i+=st)snap.insert(i);} }
 string out=o.count("out")?o["out"]:"."; FILE*lg=o.count("log")?fopen(o["log"].c_str(),"wb"):0; FILE*wv=0; vector<int16_t> wav;
 t.v8275=I("v8275",0); t.flip=I("flip",0); t.smooth=I("smooth",0); t.rate50=I("rate50",0); t.hpos=I("hpos",0)&15; t.vpos=I("vpos",0)&31; t.narrow=I("narrow",0); t.shot_speed=I("spd",0); t.dip=I("dip",0x3c);
 bool ps=o.count("pause"); if(ps)srand(I("pause",1)); int flip=t.flip;
 long clkn=0, hs_last=-1, vs_last=-1, hsf=0; St hp,hw,vp,vlines; bool ohs=0,ovs=0; long bad_sync=0,lines=0; long warm=48000000L/50*30; int vf=(t.narrow?14:!t.rate50?6:t.v8275?18:20)+(t.vpos<=8?t.vpos:(int)t.vpos-32), cr=vf>=0?0:vf<-9?9:-vf; auto hide=[&](int y){return flip?y<cr:y>=266-cr;}; // cr = lines not shown
 int dx=0,dy=-1; bool ohb=1,ovb=1; map<uint64_t,long> seen; uint64_t hm=1469598103934665603ULL; long mf=0,lastshown=-1,torn=0,back=0,rep=0,shownn=0,skip=0; map<long,long> lagh; long actw_bad=0,acth=0,acth_bad=0,pw=0;
 vector<uint64_t> hist; long fr=0; unsigned op=0; long held=0; long pt=0; long npause=0;
 auto L=[&](int ty,int ad,int d){ if(lg){unsigned char b[8]={(unsigned char)op,(unsigned char)(op>>8),(unsigned char)(op>>16),(unsigned char)(op>>24),(unsigned char)ty,(unsigned char)ad,(unsigned char)(ad>>8),(unsigned char)d};fwrite(b,1,8,lg);} };
 auto apply=[&]{ for(auto&e:ev)if(e.f==fr){ if(e.n=="coin")t.coin=e.v; else if(e.n=="s1")t.start1=e.v; else if(e.n=="s2")t.start2=e.v; else if(e.n=="fire")t.fire=e.v; else if(e.n=="tilt")t.tilt=e.v; else if(e.n=="left")t.left=e.v; else if(e.n=="right")t.right=e.v; else if(e.n=="dip")t.dip=e.v; } };
 bool rcm=o.count("rc"); long rc=I("rc",0),rct=30000000,presses=0,inpause=0; double lps=I("lp",0); long lpt=lps?48000000L*4:-1; if(rcm)srand(I("seed",1)); bool run=false; int wdiv=0; unsigned wp=0;
 auto clk=[&]{
  t.clk=0; t.eval(); bool fe=false; bool ce=T(ce);
  if(run){
   if(ce){ if(evt>=0&&--evt<0)apply(); if(T(de)){pic[T(v)][T(h)]=T(px); crt[T(v)][T(h)]=(M(crt_sh)>>15&1)&(t.v8275?M(run75):1);} fe=T(frame_end); }
   held+=T(held);
   if(M(mwr)&&(M(cpu_a)&0x7fff)==0x3076){ int n=M(cpu_do); if(n>credit)creditup+=n-credit; credit=n; } if(M(mwr))L('W',M(cpu_a),M(cpu_do)); if(M(iowr))L('O',M(cpu_a)&255,M(cpu_do)); if(M(xfer)&&(M(dack)&1)){ L('C',M(vcnt),M(mem_q)); if(M(tc))L('F',0,0); } if(M(iordstb))L('I',M(cpu_a)&255,M(cpu_di));
  }
  if(t.ce_pix){ // what the framework sees
   if(t.hsync&&!ohs){ if(hs_last>=0&&clkn>warm)hp.add(clkn-hs_last); hs_last=clkn; lines++; }
   if(!t.hsync&&ohs&&clkn>warm)hw.add(clkn-hs_last);
   if(t.vsync&&!ovs){ if(vs_last>=0&&clkn>warm){vp.add(clkn-vs_last);} vs_last=clkn; hsf=lines; }
   if(!t.vsync&&ovs&&clkn>warm)vlines.add(lines-hsf);
   if((t.hsync&&!t.hblank)||(t.vsync&&!t.vblank))bad_sync++;
   ohs=t.hsync; ovs=t.vsync;
   if(t.vblank){ if(!ovb){ acth=dy+1; if(clkn>warm){ if(acth!=266-cr)acth_bad++;
       uint64_t h=1469598103934665603ULL; for(int y=0;y<266;y++)if(!hide(y))for(int x=0;x<640;x++){h=(h^shown[flip?265-y:y][flip?639-x:x])*1099511628211ULL;}
       shownn++; long g=-1; // the board's own picture may not be finished yet (never happens: it is ahead)
       long n0=hist.size(),lo=max(0L,n0-3); for(long k=max(lo,lastshown);k<n0;k++)if(hist[k]==h){g=k;break;}
       if(g<0){ uint64_t h2=1469598103934665603ULL; for(int y=0;y<266;y++)if(!hide(y))for(int i=0;i<640;i++)h2=(h2^pic[y][i])*1099511628211ULL; if(h2==h)g=n0; }
       if(g<0)for(long k=lo;k<n0;k++)if(hist[k]==h){g=k;break;}
       if(g<0)torn++; else { if(g<lastshown)back++; else if(g==lastshown)rep++; lastshown=g; lagh[(long)hist.size()-g]++; }
       if(snap.count(fr)){ char n[300]; snprintf(n,300,"%s/f%06ld.pgm",out.c_str(),fr); FILE*gf=fopen(n,"wb"); fprintf(gf,"P5 640 266 255\n"); for(auto&r:shown)for(int i=0;i<640;i++)fputc(r[i]?255:0,gf); fclose(gf); } } dy=-1; } }
   else if(!t.hblank){ if(ohb){dy++;dx=0;} if(dy<266&&dx<640)shown[dy][dx]=t.pix; dx++; }
   else if(!ohb&&dx!=640&&clkn>warm)actw_bad++;
   ohb=t.hblank; ovb=t.vblank;
  }
  unsigned w0=t.pix|t.hsync<<1|t.vsync<<2|t.hblank<<3|t.vblank<<4; bool cp=t.ce_pix; t.clk=1; t.eval(); clkn++;
  if(cp){sampled++; if(w0!=(unsigned)(t.pix|t.hsync<<1|t.vsync<<2|t.hblank<<3|t.vblank<<4)||w0!=wp)unstable++;} wp=w0;
  if(run){
   if(M(cpu__DOT__dbg_op)){ op++; if(M(cpu__DOT__ir)==0x20)L('S',0,(M(sid_l)<<7)|(M(cpu__DOT__i75)<<6)|(M(rst65_l)<<5)|(M(rst55_l)<<4)); }
   if(M(cpu__DOT__dbg_int)){ int k=M(cpu__DOT__dbg_kind),vec=0; if(k==0){int ir=M(pic__DOT__irr)&~M(pic__DOT__imr);vec=__builtin_ctz(ir|256);} L('Q',k,vec); }
   
   if(fe&&lg){ unsigned q=2166136261U; for(auto&r:crt)for(int i=0;i<640;i++)q=(q^r[i])*16777619U; q=(q^(q>>24))&0xffffff; L('P',q&0xffff,q>>16); }
   if(fe){ uint64_t h=1469598103934665603ULL; for(int y=0;y<266;y++)if(!hide(y))for(int i=0;i<640;i++)h=(h^pic[y][i])*1099511628211ULL; hist.push_back(h); fr++; evt=1000; }
   if(T(coin_counter)&&!occ)ccp++; occ=T(coin_counter);
   if(lpt>=0&&clkn==lpt){t.pause=1;npause++;} if(lpt>=0&&clkn==lpt+(long)(48e6*lps)){t.pause=0;lpt=-1;}
   if(rc>0||t.coin&&rcm){ if(--rct<=0){ if(t.coin){t.coin=0;rct=2400000+(long)rand()%24000000;} else {t.coin=1;rc--;presses++;if(T(held))inpause++; double q=rand()/(double)RAND_MAX; double sec=rand()&1?0.02+0.2*q:0.02+1.98*q; rct=(long)(sec*48e6);} } }
   if(ps&&lpt<0&&--pt<=0){ t.pause=!t.pause; npause+=t.pause; pt=t.pause?200000+rand()%2500000:1000000+(long)rand()%12000000; }
  }
  if(++wdiv==1000){wdiv=0; if(o.count("wav"))wav.push_back((int16_t)t.audio);}
 };
 t.reset=1; FILE*f=fopen(rom.c_str(),"rb"); if(!f){puts("no rom");return 1;} int ch,a=0; while((ch=fgetc(f))!=EOF){t.dl_wr=1;t.dl_addr=a++;t.dl_data=ch;clk();} t.dl_wr=0; fclose(f);
 for(int i=0;i<200;i++)clk(); t.reset=0; clk(); run=true; pt=3000000; apply();
 while(fr<N)clk();
 if(lg)fclose(lg);
 if(o.count("wav")){ wv=fopen(o["wav"].c_str(),"wb"); uint32_t n=wav.size()*2,x; uint16_t y; fwrite("RIFF",1,4,wv);x=n+36;fwrite(&x,4,1,wv);fwrite("WAVEfmt ",1,8,wv);x=16;fwrite(&x,4,1,wv);y=1;fwrite(&y,2,1,wv);fwrite(&y,2,1,wv);x=48000;fwrite(&x,4,1,wv);x=96000;fwrite(&x,4,1,wv);y=2;fwrite(&y,2,1,wv);y=16;fwrite(&y,2,1,wv);fwrite("data",1,4,wv);fwrite(&n,4,1,wv);fwrite(wav.data(),2,wav.size(),wv);fclose(wv); }
 printf("%ld game frames in %.2f s = %.3f Hz, %u instructions, pauses %ld (%.1f s)\n",fr,clkn/48e6,fr/((clkn-held)/48e6),op,npause,held/48e6);
 printf("picture outputs at the ce_pix edge: %ld edges, different before, at or after it %ld\ncoins: %ld presses (%ld in a pause), %d credits given, credit now %02X, coin counter pulses %d\n",sampled,unstable,presses,inpause,creditup,credit,ccp);
 printf("line %.3f kHz (%ld-%ld clocks), sync %ld-%ld clocks; picture %.3f Hz (%ld-%ld), vsync %ld-%ld lines; sync outside blank %ld, wrong widths %ld, wrong heights %ld\n",48e3/(hp.s/hp.n),hp.mn,hp.mx,hw.mn,hw.mx,48e6/(vp.s/vp.n),vp.mn,vp.mx,vlines.mn,vlines.mx,bad_sync,actw_bad,acth_bad);
 printf("shown %ld, repeated %ld, not a whole board picture %ld, older than the last %ld, age:",shownn,rep,torn,back); for(auto&k:lagh)printf(" %ld:%ld",k.first,k.second); puts("");
}
