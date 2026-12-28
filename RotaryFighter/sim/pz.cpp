// pz <img> <game> <out> <seconds of play> <pauses> <menu changes>: one line a picture with hashes of all writes and of the sound,
// both timed by the clocks outside the pauses; and the length of every sync pulse and line
#include "Vpztop.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <map>
#include <algorithm>
typedef unsigned long long U;
int main(int c,char**v){auto*t=new Vpztop;int g=atoi(v[2]);double S=atof(v[4]);int np=atoi(v[5]),nm=atoi(v[6]);FILE*o=fopen(v[3],"w");
 t->game=g;t->sw=g==2?0x83:0x19;t->reset=1;t->joy=0;t->pause=0;t->flip=t->red=0;t->overlay=1;t->dl_wr=0;t->ha=t->va=t->sh=0;auto tick=[&]{t->clk_sys=0;t->eval();t->clk_sys=1;t->eval();};
 FILE*f=fopen(v[1],"rb");int x,a=0;while((x=fgetc(f))!=EOF){t->dl_wr=1;t->dl_addr=a++;t->dl_data=x;tick();}t->dl_wr=0;for(int i=0;i<1000;i++)tick();t->reset=0;
 const double F=40e6;U N=S*F;
 // play: the same in every run, by unpaused time
 std::vector<std::pair<U,std::pair<int,int>>> ev;srand(77+g);auto R=[&](int k){return rand()%k;};
 auto hold=[&](double at,int b,double d){ev.push_back({(U)(at*F),{b,1}});ev.push_back({(U)((at+d)*F),{b,0}});};
 hold(2.5,7,.2);hold(4,5,.2);for(double s=9;s<S;s+=.13+.0001*R(400))hold(s,4,.07);for(double s=9;s<S;){double d=.15+.001*R(900);int b=R(5);if(b<4)hold(s,b<2?1:0,d-.02);s+=d;}for(double s=12;s<S;s+=5)hold(s,7,.03+.001*R(900));
 std::sort(ev.begin(),ev.end());
 // pauses: random moment and length; menu: random moments
 srand(4242+g);auto big=[&](U n){return (U)(rand()/(RAND_MAX+1.0)*n);};std::vector<U> ps;for(int i=0;i<np;i++)ps.push_back(2*40000000ull+big(N-3*40000000ull));std::sort(ps.begin(),ps.end());std::vector<U> mn;for(int i=0;i<nm;i++)mn.push_back(big(N));std::sort(mn.begin(),mn.end());
 U T=0,L=0,off=0,hw=1469598103934665603ull,hs=hw,mw=0;size_t e=0,pi=0,mi=0;int pv=1;long pic=0,holds=0,wrong=0;int oh=0,ohs=0,ovs=0;U ths=0,tvs=0,lh=0,lv=0;std::map<long,long> wh,ph,wv,pv2;
 while(L<N){while(e<ev.size()&&ev[e].first<=L){auto&q=ev[e++].second;if(q.second)t->joy|=1u<<q.first;else t->joy&=~(1u<<q.first);}
  if(!t->pause&&off==0&&pi<ps.size()&&ps[pi]<=L){t->pause=1;off=T+(U)((.01+.0001*R(1500))*F);pi++;}else if(t->pause&&T>=off){t->pause=0;off=T+1000000;}else if(!t->pause&&off&&T>=off)off=0;
  while(mi<mn.size()&&mn[mi]<=L){int k=R(6);if(k==0)t->flip^=1;if(k==3)t->ha=R(13);if(k==4)t->va=R(13);if(k==5)t->sh=R(3);if(k==1)t->overlay^=1;if(k==2)t->red^=1;mi++;}
  int h=t->held;tick();T++;
  if(!h){L++;if(t->wr){hw=(hw^(L<<26^(U)t->io<<24^(U)t->a<<8^t->d))*1099511628211ull;mw++;}if(L%200==100)hs=(hs^(U)t->audio)*1099511628211ull;if(L%670720==0)fprintf(o,"%ld %016llx %016llx\n",pic++,hw,hs);}
  if(h&&!oh)holds++;oh=h;
  int q=t->hs;if(q&&!ohs){if(lh)ph[T-lh]++;lh=T;ths=T;}if(!q&&ohs&&ths)wh[T-ths]++;ohs=q;q=t->vs;if(q&&!ovs){if(lv)pv2[T-lv]++;lv=T;tvs=T;}if(!q&&ovs&&tvs)wv[T-tvs]++;ovs=q;
 }
 auto show=[&](const char*n,std::map<long,long>&m){printf("  %s:",n);for(auto&k:m)printf(" %ld clocks x %ld",k.first,k.second);puts("");};
 printf("game %d: %.1f s of play, %ld pauses in force, %zu asked, %zu menu changes, %.1f s paused, %llu clocks with a write\n",g,L/F,holds,pi,mi,(T-L)/F,mw);
 show("hsync width",wh);show("line",ph);show("vsync width",wv);show("picture",pv2);fclose(o);return 0;}
