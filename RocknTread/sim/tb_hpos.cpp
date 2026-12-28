// H Position (rtl/crtc.sv): two raster generators side by side, B with an offset.
// Everything but the horizontal sync must be the same on every clock, and the
// sync must be the same pulse, <offset> dots earlier. Also with the odd sizes
// the games write while starting up, and with porches too short for the offset.
#include "Vcrtc_pair.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(){auto*t=new Vcrtc_pair;int fail=0;
 struct W{int f,a,d;};std::vector<W> none,start{{1,0,9},{1,1,0xfc0},{1,2,0xec0},{1,3,0xff0},{1,4,0xfd2},{2,5,0xe80},{3,5,0xfd9},{3,6,0xf20},{3,7,0xff0},{3,8,0xfe8},{4,0,0},{5,0,8}},tight{{1,3,0x1000-4},{1,4,0x1000-60}};
 for(int s=0;s<3;s++)for(int h=-16;h<16;h++){auto&w=s==0?none:s==1?start:tight;t->reset=1;t->hpos=0;t->we=0;long other=0,moved=0,n=0,in_pic=0;std::vector<long>ra,rb,fa,fb;int pa=0,pb=0,fr=0,pv=0;size_t i=0;bool hv=0;
  for(long k=0;k<48000000/59*9L;k++){t->clk=0;t->eval();t->clk=1;t->eval();if(k==8)t->reset=0;if(k>1000)t->hpos=h&31;
   t->we=0;if(i<w.size()&&fr>=w[i].f&&k%64==0){t->we=1;t->addr=w[i].a;t->din=w[i].d;i++;}
   if(t->diff)other++;bool a=t->hs_a,b=t->hs_b;if(b&&!t->hb)in_pic++;
   if(fr>=6){if(a&&!pa)ra.push_back(k);if(b&&!pb)rb.push_back(k);if(!a&&pa)fa.push_back(k);if(!b&&pb)fb.push_back(k);n++;if(a!=b)moved++;}
   pa=a;pb=b;if(t->vb&&!pv)fr++;pv=t->vb;}
  int want=h; if(s==2)want=h>3?3:h<-3?-3:h;
  bool ok=!other&&!in_pic&&ra.size()>300&&rb.size()>300;long d=0;
  if(ok){size_t j=2;while(rb[j]<ra[1]-300)j++; d=ra[1]-rb[j]; if(d<-1500||d>1500){j--;d=ra[1]-rb[j];}
   for(size_t q=1;q+3<ra.size()&&j+q+3<rb.size();q++){if(ra[q]-rb[j+q-1]!=d)ok=0;}
   for(size_t q=1;q+3<fb.size();q++)if(fb[q]-fb[q-1]!=3072)ok=0;
   if(d!=want*8L)ok=0; if(!h&&moved)ok=0;}
  if(!ok)fail++; if(!ok||h==0||h==12||h==-12||s==2)printf("sizes %d offset %+3d: sync %+ld dots early, other signals differ on %ld clocks, sync inside the picture %ld, lines %zu %s\n",s,h,d/8,other,in_pic,rb.size(),ok?"ok":"FAIL");}
 puts(fail?"FAIL":"PASS");return fail;}
