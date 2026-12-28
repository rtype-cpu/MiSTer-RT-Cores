// controls: steps for mouse, pad and stick, largest number of steps between two readings, buttons
#include "Vcontrols.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
static Vcontrols*t; static long n=0; static int ph,pv,H,V,mh,mv,lh,lv; static bool m24;
static void clk(){ t->clk=1;t->eval();t->clk=0;t->eval(); n++;
	auto d=[](int a,int b){ int x=(a-b)&15; return x>7?x-16:x; };
	H+=d(t->track_h,ph);V+=d(t->track_v,pv); lh+=d(t->track_h,ph); lv+=d(t->track_v,pv); ph=t->track_h;pv=t->track_v;
	if(n%196608==0){ if(abs(lh)>mh)mh=abs(lh); if(abs(lv)>mv)mv=abs(lv); lh=lv=0; } }
static void show(const char*s){ printf("%-46s right %5d  up %5d   most between two readings %d %d\n",s,H,V,mh,mv); H=V=mh=mv=0; }
static void ms(double x){ long e=n+(long)(x*48384); while(n<e) clk(); }
static void mouse(int dx,int dy){ m24=!m24; t->mouse=((unsigned)m24<<24)|((dy&255)<<16)|((dx&255)<<8)|((dy<0)<<5)|((dx<0)<<4); }
int main(){ t=new Vcontrols; t->ball_speed=0; ms(5); H=V=0;
	const char*sp[]={"normal","slow","fast","fastest"}; char b[99];
	for(int s=0;s<4;s++){ t->ball_speed=s; for(int i=0;i<100;i++){ mouse(4,0); ms(8); } ms(50); snprintf(b,99,"mouse 100 x 4 right, %s",sp[s]); show(b); }
	t->ball_speed=0; for(int i=0;i<100;i++){ mouse(-3,5); ms(8); } ms(50); show("mouse 100 x (3 left, 5 up), normal");
	for(int i=0;i<400;i++){ mouse(1,-1); ms(8); } ms(50); show("mouse 400 x (1 right, 1 down), normal");
	for(int i=0;i<20;i++){ mouse(120,-120); ms(8); } ms(300); show("mouse 20 x (120 right, 120 down), normal");
	for(int s=0;s<4;s++){ t->pad_speed=s; t->joy1=1; ms(1000); t->joy1=0; ms(50); snprintf(b,99,"pad 1 s right, %s",sp[s]); show(b); }
	t->pad_speed=0; t->joy2=2|8; ms(1000); t->joy2=0; ms(50); show("pad 2 1 s left and up, normal"); t->joy1=4; ms(20); t->joy1=0; ms(50); show("pad 20 ms down, normal");
	t->ana1=0x007F; ms(1000); t->ana1=0; ms(50); show("stick 1 s right, full, normal"); t->ana2=0x8000; ms(1000); t->ana2=0; ms(50); show("stick 2 1 s up, full, normal"); t->ana1=0x0A0A; ms(1000); show("stick in the dead zone");
	t->ana1=0; for(int i=4;i<11;i++){ t->joy1=1<<i; ms(1); printf("button %d: sys_n %02X pause %d\n",i,t->sys_n,t->pause); t->joy1=0; ms(1);} t->joy1=1<<9; ms(1); t->joy1=0; ms(1); printf("self test pressed again: sys_n %02X\n",t->sys_n);
}
