// Shorter Picture (rtl/short_line.sv) beside a machine without it, through MiSTer's arcade_video. See short_top.sv, build_short.sh.
//   1 each size with Flip Screen off and on and five H Positions: the same 320x224 dots, where they start and end, the syncs
//   2 every size to every other at random clocks, with pauses and new H Positions in between: on every clock the horizontal sync is the other
//     machine's; one vertical sync of 8 lines a picture, 263 lines apart or one more or less at a change; whole pictures only; composite sync
//   3 the sizes the games write while they start up, also with 8 MHz dots: the horizontal sync again
#include "Vshort_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <deque>
#include <map>
#include <random>
#include <vector>
using namespace std;const long L=3072,V=263;typedef vector<uint32_t>Pic;
struct Mon{bool ph=0,pv=0,pd=0;long hr=-1,vr=-1;long line=0;Pic p;long x=0,rows=0;long bad=0;long first=0,lastc=0;map<long,long>w,s,e,vl;vector<Pic>done;bool keep=1;
 void f(long k,bool ce,bool de,bool h,bool v,uint32_t c){
  if(h&&!ph){hr=k;line++;}
  if(ce){if(de){if(!pd){first=k;s[k-hr]++;x=0;}p.push_back(c);x++;lastc=k;}else if(pd){e[k-hr]++;w[k-first]++;rows++;if(x!=320)bad++;}pd=de;}
  if(de&&h)bad++;
  if(v&&!pv){if(vr>=0)vl[line]++;line=0;vr=k;if(rows)done.push_back(p);if(rows&&rows!=224)bad++;p.clear();rows=0;}
  ph=h;pv=v;}};
int main(int c,char**v){int fail=0;mt19937 g(c>1?atoi(v[1]):1);int nch=c>2?atoi(v[2]):60;bool quick=c>3;auto*t=new Vshort_top;long k=0,hdiff=0,cebad=0,lastce=-99,csb=0,cr=-1;bool pcs=0;bool strict=1;map<long,long>cw;
 Mon A,B;t->seed=0x5a17;t->reset=1;int lag=-1;deque<bool>q;long vsr[2]={0,0},vsd=0;bool pa=0,pb=0;
 auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();k++;if(k==100)t->reset=0;
  // the reference may be one clock early (an older version without the option's register)
  q.push_back(t->a_h);bool ah=t->a_h;if(lag==1&&q.size()>1)ah=q[q.size()-2];if(q.size()>4)q.pop_front();
  if(lag<0&&k>5*L*V){static bool x1=0,y1=0;static long ka=0;if(t->a_h&&!x1)ka=k;if(t->b_h&&!y1&&ka)lag=k-ka;x1=t->a_h;y1=t->b_h;}
  if(lag>=0&&k>6*L*V&&ah!=t->b_h)hdiff++;
  if(t->b_ce){if(strict&&k-lastce<6&&k>L*V)cebad++;lastce=k;}
  if(t->a_v&&!pa)vsr[0]=k;if(t->b_v&&!pb){vsr[1]=k;vsd=k-vsr[0];}pa=t->a_v;pb=t->b_v;
  if(t->b_cs!=pcs){if(t->b_cs)cr=k;else if(cr>6*L*V){long w=k-cr;cw[w]++;}pcs=t->b_cs;}
  A.f(k,t->a_pe,t->a_de,t->a_h,t->a_v,t->a_p);B.f(k,t->b_pe,t->b_de,t->b_h,t->b_v,t->b_p);};
 auto run=[&](long n){while(n--)tick();};
 run(8*L*V);printf("option off: output %d clock(s) after the reference\n",lag);
 long sum=0;for(int f=0;f<(quick?0:2);f++)for(int h:{0,3,12,-5,-12})for(int s=0;s<4;s++){t->flip_osd=f;t->hpos=h&31;t->shorter=s;run(3*L*V);A.w.clear();A.s.clear();A.e.clear();B.w.clear();B.s.clear();B.e.clear();A.done.clear();B.done.clear();run(3*L*V);
  // the picture made of random tiles is the same in every frame, but not all one colour
  bool ok=A.done.size()>=2&&B.done.size()>=2;for(size_t i=1;ok&&i<min(A.done.size(),B.done.size());i++)ok=A.done[i]==B.done[i]&&A.done[i].size()==320*224;
  map<uint32_t,int>col;if(ok)for(auto x:A.done[1])col[x]++;ok=ok&&col.size()>1000&&B.w.size()==1&&B.s.size()==1;long want[]={2560,2400,2240,2136};ok=ok&&B.w.begin()->first==want[s]&&vsd==lag+(s?L:0);
  long ca=A.s.begin()->first*2+A.w.begin()->first,cb=B.s.begin()->first*2+B.w.begin()->first;ok=ok&&labs(ca-cb)<=16;
  if(!ok){fail++;for(int m=0;m<2;m++)for(auto&x:(m?B:A).w)printf("   machine %d: width %ld x%ld\n",m,x.first,x.second);}
  if(!f||!ok)printf("flip %d, H %+3d, size %d: picture %s, %ld colours, from %ld to %ld clocks after the sync (reference %ld to %ld), middle %+.1f clocks, vertical sync %+ld clocks\n",f,h,s,ok?"the same":"WRONG",(long)col.size(),B.s.begin()->first,B.s.begin()->first+B.w.begin()->first,A.s.begin()->first,A.s.begin()->first+A.w.begin()->first,(cb-ca)/2.0,vsd);}
 A.bad=B.bad=0;B.vl.clear();cw.clear();t->flip_osd=1;t->hpos=0;long changes=0;int cur=t->shorter;run(L*V);B.done.clear();A.done.clear();
 for(int i=0;i<max(nch,2);i++){run(uniform_int_distribution<long>(0,L*V-1)(g));int n=(cur+1+g()%3)%4;cur=n;t->shorter=n;changes++;if(g()%3==0)t->hpos=(int(g()%25)-12)&31;t->pause=g()%4==0;run(2*L*V);if(!t->hpos)t->hpos=0;}
 long wrong=0;Pic ref=A.done.back();for(auto&x:B.done)if(x!=ref)wrong++;for(auto&x:A.done)if(x!=ref)wrong++;
 long odd=0;for(auto&x:B.vl){if(x.first<262||x.first>264)fail++;if(x.first!=263)odd+=x.second;}
 // a composite pulse is 240 clocks or a line without the sync; H Position changes make one line longer or shorter
 printf("%ld changes, %zu pictures, %ld not whole or not the same, %ld of 262 or 264 lines, other faults %ld, horizontal sync different on %ld clocks, dots closer than 6 clocks %ld\ncomposite pulses:",changes,B.done.size(),wrong,odd,B.bad,hdiff,cebad);for(auto&x:cw)printf(" %ld x%ld",x.first,x.second);puts("");
 if(wrong||B.bad||hdiff||cebad)fail++;
 // registers of the controller, value = 0x1000 - n; the line count 487 of Rock'n Tread 2, 8 MHz dots with 384 a line, then the usual ones
 strict=0;hdiff=0;struct W{int a,d;};vector<vector<W>>sets={{{0,9},{1,0x1000-128},{2,0x1000-384},{3,0x1000-32},{4,0x1000-72}},{{5,0x1000-263}},{{0,0},{1,0xfc0},{2,0xec0},{3,0xff0},{4,0xfd2},{5,0xfd9},{6,0xf20},{7,0xff0},{8,0xfe8}},{{0,8}}};
 for(int s=0;s<4;s++){t->shorter=s;t->pause=0;for(auto&w:sets){for(auto&x:w){t->we=1;t->addr=x.a;t->din=x.d;tick();t->we=0;run(5000+g()%20000);}run(4*L*V);}A.done.clear();B.done.clear();run(3*L*V);bool ok=B.done.size()>1&&B.done.back()==A.done.back()&&hdiff==0;if(!ok)fail++;printf("start-up sizes, size %d: horizontal sync different on %ld clocks, picture afterwards %s\n",s,hdiff,ok?"the same":"WRONG");}
 puts(fail?"FAIL":"PASS");return fail;}
