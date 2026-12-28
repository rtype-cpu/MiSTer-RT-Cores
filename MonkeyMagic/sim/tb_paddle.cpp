#include "Vpaddle.h"
#include <cstdio>
int bad=0; Vpaddle*t; void tk(int n=1){while(n--){t->clk=0;t->eval();t->clk=1;t->eval();}}
void fr(int n=1){while(n--){t->frame=1;tk();t->frame=0;tk(20);}}
void ck(const char*s,int w){bool ok=t->pos==w; if(!ok)bad++; printf("%-44s pos %3d expected %3d %s\n",s,t->pos,w,ok?"ok":"BAD");}
void sp(int d){t->spinner=((t->spinner^256)&256)|(d&255);tk(3);}
void ms(int d){t->mouse=((t->mouse^(1<<24))&(1<<24))|((d<0)<<4)|((d&255)<<8);tk(3);}
int main(){t=new Vpaddle; t->reset=1;tk(4);t->reset=0;fr(2);ck("reset",120);
 sp(10);fr();ck("spinner +10",130); sp(-20);fr();ck("spinner -20",110); sp(127);sp(127);fr();ck("spinner far right",224); sp(-128);sp(-128);fr();ck("spinner far left",16);
 t->spin_sens=1;sp(10);fr();ck("spinner +10 at 200%",36); t->spin_sens=2;sp(10);fr();ck("spinner +10 at 400%",76); t->spin_sens=3;sp(-10);fr();ck("spinner -10 at 50%",71);t->spin_sens=0;
 t->spin_rev=1;sp(5);fr();ck("spinner +5 reversed",66);t->spin_rev=0;
 ms(20);fr();ck("mouse +20",76); ms(-40);fr();ck("mouse -40",56);
 t->stick=127;tk(3);fr();ck("stick right",224); t->stick=-127;tk(3);fr();ck("stick left",16); t->stick=0;tk(3);fr();ck("stick middle",120);
 t->stick=1;tk(3);sp(10);t->stick=0;tk(3);fr();ck("stick noise leaves the spinner alone",130);
 t->pot=255;tk(3);fr();ck("paddle full right",224); t->pot=0;tk(3);fr();ck("paddle full left",16); t->pot=128;tk(3);fr();ck("paddle middle",120);
 t->right=1;fr(10);t->right=0;fr();ck("pad right 10 pictures",160); t->left=1;fr(60);t->left=0;fr();ck("pad left 60 pictures",16);
 t->pad_speed=3;t->right=1;fr(10);t->right=0;fr();ck("pad right 10, faster",96); t->right=1;fr(60);ck("pad right stops at the end",224); t->left=1;fr(5);ck("left+right does nothing",224);
 printf("%d bad\n",bad);return bad;}
