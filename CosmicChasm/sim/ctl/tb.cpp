// controls.sv on its own: how far each device turns the ship, and coin presses of 0.1, 0.5 and 2 s
#include "Vcontrols.h"
#include <cstdio>
Vcontrols*t;int coins=0,co=0,len=0,mx=0;
void ck(int n){for(int i=0;i<n;i++){t->clk=0;t->eval();t->clk=1;t->eval();if((t->coin&1)&&!co)coins++;co=t->coin&1;}}
int tot=0,old=0;void frame(){ck(50);int d=t->dial;tot+=(signed char)(d-old);old=d;}
int run(int n){tot=0;for(int i=0;i<n;i++)frame();return tot;}
int main(){t=new Vcontrols;run(5);
 for(int s=0;s<4;s++){t->speed=s;printf("speed %d:",s);
  t->right=1;int a=run(57);t->right=0;run(2);t->left=2;int b=run(57);t->left=0;run(2);printf(" pad 1 s %d / %d,",a,b);
  t->right=1;a=run(5);t->right=0;run(2);printf(" tap of 5 pictures %d,",a);
  for(int v:{10,40,127,-127}){t->stick_1=v&255;printf(" stick %d: %d",v,run(57));}t->stick_1=0;run(2);
  tot=0;for(int i=0;i<24;i++){t->spinner_1=(((t->spinner_1>>8)^1)<<8)|4;ck(20);}frame();printf(", spinner 96: %d",tot);
  tot=0;for(int i=0;i<24;i++){t->spinner_2=(((t->spinner_2>>8)^1)<<8)|(256-4);ck(20);}frame();printf(" / %d",tot);
  tot=0;for(int i=0;i<24;i++){t->mouse=(((t->mouse>>24)^1)<<24)|(8<<8);ck(20);}frame();printf(", mouse 192: %d",tot);
  tot=0;for(int i=0;i<50;i++){t->paddle_1+=2;frame();}printf(", paddle 100: %d\n",tot);}
 t->speed=0;t->reverse=1;t->right=1;printf("reverse pad %d\n",run(57));t->right=0;
 for(int n:{6,28,114}){coins=0;t->coin_in=1;run(n);t->coin_in=0;run(12);printf("coin press of %d pictures: %d pulses\n",n,coins);}}
