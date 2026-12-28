// controls.sv alone: how far each controller turns the wheel, the pedal and the gear
#include "Vcontrols.h"
#include <cstdio>
Vcontrols t; int deg(int c){ int g=~c&63,p=0; for(;g;g>>=1)p^=g; return p; }
long total=0; int last=0;
void clk(){t.clk=0;t.eval();t.clk=1;t.eval();int w=deg(t.wheel_code);int d=(w-last)&63;if(d>31)d-=64;total+=d;last=w;}
void pic(int n){for(int i=0;i<n;i++){t.tick=1;clk();t.tick=0;for(int k=0;k<20;k++)clk();}}
void zero(){pic(2);total=0;}
#define SAY(...) printf(__VA_ARGS__)
int main(){
	t.reset=1;clk();clk();t.reset=0;last=deg(t.wheel_code);
	zero();t.joy=1;pic(1);SAY("pad right, 1 picture: %ld",total);pic(9);SAY(", 10: %ld",total);pic(50);SAY(", 60: %ld\n",total);t.joy=0;
	zero();t.joy=2;pic(60);SAY("pad left, 60: %ld\n",total);t.joy=3;zero();pic(20);SAY("both: %ld\n",total);t.joy=0;
	for(int x:{10,20,64,127,-128}){zero();t.stick_l=x&255;pic(60);SAY("stick x %d, 60 pictures: %ld\n",x,total);t.stick_l=0;}
	t.stick_direct=1;zero();for(int x=0;x<=127;x++){t.stick_l=x;pic(1);}SAY("stick is wheel, 0 to 127: %ld",total);for(int x=127;x>=-128;x--){t.stick_l=x&255;pic(1);}SAY(", to -128: %ld",total);for(int x=-128;x<=0;x++){t.stick_l=x&255;pic(1);}SAY(", back to 0: %ld\n",total);t.stick_direct=0;
	zero();for(int i=0;i<20;i++){t.spinner=(t.spinner^256)&256|1;pic(1);}SAY("spinner 20 x +1: %ld",total);for(int i=0;i<20;i++){t.spinner=(t.spinner^256)&256|0xFF;pic(1);}SAY(", 20 x -1: %ld\n",total);
	zero();for(int i=0;i<10;i++){t.mouse=((t.mouse^(1<<24))&(1<<24))|(8<<8);pic(1);}SAY("mouse 10 x +8: %ld",total);for(int i=0;i<10;i++){t.mouse=((t.mouse^(1<<24))&(1<<24))|(0xF8<<8)|16;pic(1);}SAY(", 10 x -8: %ld\n",total);
	zero();for(int x=0;x<256;x++){t.paddle=x;pic(1);}SAY("paddle 0 to 255: %ld",total);for(int x=255;x>=0;x--){t.paddle=x;pic(1);}SAY(", back: %ld\n",total);
	for(int s=0;s<4;s++){t.steer_speed=s;zero();t.joy=1;pic(60);SAY("speed %d: %ld  ",s,total);t.joy=0;}t.steer_speed=0;t.steer_rev=1;zero();t.joy=1;pic(60);SAY("reversed: %ld\n",total);t.joy=0;t.steer_rev=0;
	auto ped=[&]{int g=(~t.pedal_code)&31;/* position 0-31 of 64 */int p=0;for(;g;g>>=1)p^=g;return p;};
	SAY("pedal up: %d",ped());t.joy=16;for(int i=0;i<12;i++){pic(1);SAY(" %d",ped());}t.joy=0;for(int i=0;i<9;i++){pic(1);SAY(" %d",ped());}SAY("\n");
	for(int y:{0,-20,-64,-100,-128,60}){t.stick_l=(y&255)<<8;pic(20);SAY("stick y %d: %d  ",y,ped());}t.stick_l=0;t.stick_r=0x8000;pic(20);SAY("right stick up: %d\n",ped());t.stick_r=0;
	SAY("gear %d",t.gear);t.joy=32;pic(3);SAY(" shift %d",t.gear);t.joy=0;pic(1);t.joy=32;pic(3);SAY(" shift %d",t.gear);t.joy=128;pic(1);t.joy=0;SAY(" high %d",t.gear);t.joy=64;pic(1);t.joy=0;SAY(" low %d",t.gear);t.start_high=1;t.reset=1;clk();t.reset=0;SAY(" reset, start high %d\n",t.gear);
}
