#include "Vpaddle.h"
#include <cstdio>
int bad=0; Vpaddle*t; void tk(int n=1){while(n--){t->clk=0;t->eval();t->clk=1;t->eval();}}
void fr(int n=1){while(n--){t->frame=1;tk();t->frame=0;tk(20);}}
void ck(const char*s,int w){bool ok=t->pos==w; if(!ok)bad++; printf("%-44s pos %3d expected %3d %s\n",s,t->pos,w,ok?"ok":"BAD");}
void sp(int d){t->spinner=((t->spinner^256)&256)|(d&255);tk(3);}
void ms(int d){t->mouse=((t->mouse^(1<<24))&(1<<24))|((d<0)<<4)|((d&255)<<8);tk(3);}
int main(){t=new Vpaddle; t->reset=1;tk(4);t->reset=0;fr(2);ck("reset",137);
 sp(10);fr();ck("spinner +10",147); sp(-20);fr();ck("spinner -20",127); sp(127);sp(127);fr();ck("spinner far right",234); sp(-128);sp(-128);fr();ck("spinner far left",41);
 t->spin_sens=1;sp(10);fr();ck("spinner +10 at 200%",61); t->spin_sens=2;sp(10);fr();ck("spinner +10 at 400%",101); t->spin_sens=3;sp(-10);fr();ck("spinner -10 at 50%",96);t->spin_sens=0;
 t->spin_rev=1;sp(5);fr();ck("spinner +5 reversed",91);t->spin_rev=0;
 ms(20);fr();ck("mouse +20",101); ms(-40);fr();ck("mouse -40",81);
 t->stick=127;tk(3);fr();ck("stick right",234); t->stick=-127;tk(3);fr();ck("stick left",41); t->stick=0;tk(3);fr();ck("stick middle",138);
 t->stick=1;tk(3);sp(10);t->stick=0;tk(3);fr();ck("stick noise leaves the spinner alone",148);
 t->pot=255;tk(3);fr();ck("paddle full right",234); t->pot=0;tk(3);fr();ck("paddle full left",41); t->pot=128;tk(3);fr();ck("paddle middle",138);
 t->right=1;fr(10);t->right=0;fr();ck("pad right 10 pictures",178); t->left=1;fr(60);t->left=0;fr();ck("pad left 60 pictures",41);
 t->pad_speed=3;t->right=1;fr(10);t->right=0;fr();ck("pad right 10, faster",121); t->right=1;fr(60);ck("pad right stops at the end",234); t->left=1;fr(5);ck("left+right does nothing",234);
 printf("%d bad\n",bad);return bad;}
