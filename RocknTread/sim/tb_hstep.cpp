// H Position changed while the game runs. tb_hstep steps | pairs <part> <of>
//   steps: every step of the menu, once round in both directions, with Flip Screen off, on, and with pause pressed now and then
//   pairs: every value to every other one
// The broad pulses of MiSTer's composite sync are one clock longer than the line without its sync, at every position.
// Each change comes at a random clock. Counted from sync to sync, on every line and picture: one full horizontal sync a line, one
// vertical sync a picture, no part of a sync in the picture. The line in which the new value is taken is longer or shorter by the step.
#include "Vhstep_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <array>
#include <random>
#include <vector>
using namespace std;
int main(int c,char**v){bool all=c>1&&!strcmp(v[1],"pairs");int part=c>2?atoi(v[2]):0,of=c>3?atoi(v[3]):1;mt19937 g(7+part);
 vector<array<int,2>>q;for(int n=0;n<=12;n++)q.push_back({n,0});for(int n=-12;n<0;n++)q.push_back({n,0});int M=q.size();
 vector<pair<int,int>>ch;if(all){for(int a=0;a<M;a++)for(int b=0;b<M;b++)if(a!=b&&(a*M+b)%of==part)ch.push_back({q[a][0],q[b][0]});}
 else for(int d=0;d<2;d++)for(int i=0;i<M;i++){int a=d?(M-i)%M:i,b=d?(M-i-1)%M:(i+1)%M;ch.push_back({q[a][0],q[b][0]});}
 int fail=0;const long L=384*8,V=263;
 for(int mode=0;mode<(all?1:3);mode++){auto*t=new Vhstep_top;t->reset=1;t->hpos=0;long k=0,lines=0,pics=0,odd=0,bad=0,oddat[2]={999,-1},csbad=0;
  long hr=-1,hf=-1,vr=-1,line=0,since=0,heldc=0;int ph=0,pv=0,pc=0,pd=0;long cr=-1;long at=20*V*L;size_t i=0;int cur=0,exp=0;bool first=all;long want=0;int dl=0;bool taken=1;int got=0;
  auto tick=[&]{t->clk=0;t->eval();t->clk=1;t->eval();k++;if(k==100)t->reset=0;t->flip_osd=mode==1;heldc+=t->held;if(mode==2)t->pause=(k/700001)%3==1;
   if(t->hs&&!ph){if(hr>=0&&vr>=0){long l=k-hr;lines++;line++;if(l!=L){odd++;if(taken||l!=want){bad++;if(bad<9)printf("line of %ld clocks after picture line %ld, wanted %ld\n",l,line,want);}else{taken=1;if(line<oddat[0])oddat[0]=line;if(line>oddat[1])oddat[1]=line;}}}hr=k;}
   if(!t->hs&&ph&&hr>=0&&k-hr!=30*8)if(k>4*V*L){bad++;if(bad<9)printf("sync of %ld clocks\n",k-hr);}
   if(t->hs&&t->de){bad++;}
   if(t->vs&&!pv){if(vr>=0){pics++;if(line!=V){bad++;if(bad<9)printf("%ld lines in a picture\n",line);}}vr=k;line=0;}
   if(!t->vs&&pv&&line!=8&&k>4*V*L){bad++;if(bad<9)printf("vertical sync of %ld lines\n",line);}
   if(k>4*V*L){if(t->cs!=pc){if(t->cs)cr=k;else if(cr>0){long w=k-cr;got++;if(w!=240&&w!=L-239){csbad++;if(csbad<9)printf("composite pulse of %ld clocks, line %ld\n",w,line);}}}}
   ph=t->hs;pv=t->vs;pc=t->cs;pd=t->de;};
  while(k<3*V*L)tick();
  auto set=[&](int b){uniform_int_distribution<long>u(0,V*L-1);long e=k+u(g);while(k<e)tick();if(!taken){printf("value %d never taken\n",cur);bad++;}want=L-8*(b-cur);taken=(b==cur);cur=b;t->hpos=b&31;e=k+V*L+V*L/8;while(k<e)tick();};
  for(auto&p:ch){if(cur!=p.first)set(p.first);set(p.second);}
  if(bad||csbad||odd<(long)ch.size())fail++;
  printf("%s%s: %zu changes, %ld lines, %ld pictures, held %ld %%, %ld lines of another length (picture lines %ld to %ld after the vertical sync), other faults %ld, composite pulses %d, wrong %ld\n",all?"every pair":"menu steps",mode==1?", Flip on":mode==2?", pauses":"",ch.size(),lines,pics,heldc*100/k,odd,oddat[0],oddat[1],bad,got,csbad);delete t;}
 puts(fail?"FAIL":"PASS");return fail;}
