// Every controller button and every key, from the joystick word to the word the
// 68000 reads at BE0002 and BE0004. Bits and polarity below are MAME's input
// list for the five sets (tetrisp2.cpp, INPUT_PORTS_START( rockn )).
#include "Vinputs_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
struct In{const char*name;int joy,key;char port;int mask;};
static const In L[]={{"Right",0,0x174,'P',0x40},{"Left",1,0x16b,'P',0x04},{"Down",2,0x172,'P',0x08},{"Up",3,0x175,'P',0x80},
 {"Button 1",4,0x014,'P',0x10},{"Button 2",5,0x011,'P',0x20},{"Start",6,0x016,'S',0x04},{"Coin",7,0x02e,'S',0x40},
 {"Service",8,0x046,'S',0x20},{"Test",9,0x006,'S',0x10},{"Pause",10,0x04d,'-',0},{"Coin 2",11,0x036,'S',0x80}};
int main(){
 // move.w $BE0002,d0; move.w $BE0004,d1; move.w $BE0008,d2; bra
 uint8_t rom[0x400];memset(rom,0xff,sizeof rom);const uint8_t vec[]={0,0x10,0xff,0xfc,0,0,2,0},prg[]={0x30,0x39,0,0xbe,0,2,0x32,0x39,0,0xbe,0,4,0x34,0x39,0,0xbe,0,8,0x60,0xec};
 memcpy(rom,vec,8);memcpy(rom+0x200,prg,sizeof prg);int bad=0,n=0;
 for(int first=0;first<2;first++){
  auto*t=new Vinputs_top;t->first=first;t->dsw=0xa55a;t->reset=1;int P=-1,S=-1,D=-1,tog=0;
  auto run=[&](int k){while(k--){t->clk=0;t->eval();bool q=t->prg_req;uint32_t a=t->prg_ra*8;t->clk=1;t->eval();t->prg_ok=q&&!t->prg_ok;uint64_t x=~0ull;if(a+8<=sizeof rom)memcpy(&x,rom+a,8);t->prg_rd=x;
   if(t->t_rd){if((t->t_a&~1u)==0xbe0002)P=t->t_q;if((t->t_a&~1u)==0xbe0004)S=t->t_q;if((t->t_a&~1u)==0xbe0008)D=t->t_q;}}};
  auto look=[&](const char*how,const char*name,int p,int s){P=S=-1;run(3000);n++;bool ok=P==p&&S==s;bad+=!ok;if(!ok||!first)printf("%-4s %-13s %-9s BE0002 %04X BE0004 %04X%s\n",ok?"ok":"BAD",how,name,P,S,ok?"":"  <-- not as in MAME");};
  auto key=[&](int c,int on){tog^=1;t->ps2_key=tog<<10|on<<9|c;run(10);};
  run(200);t->reset=0;run(3000);look("","nothing",0xffcf,0xffff);if(D!=0xa55a){printf("BAD switches %04X\n",D);bad++;}
  for(auto&i:L){int p=0xffcf^(i.port=='P'?i.mask:0),s=0xffff^(i.port=='S'?i.mask:0);
   for(int w=0;w<3;w++){const char*how=w==0?"controller 1":w==1?"controller 2":"keyboard";
    auto set=[&](int on){if(w==0)t->joystick_0=on<<i.joy;else if(w==1)t->joystick_1=on<<i.joy;else key(i.key,on);run(20);};
    if(i.port=='-'){set(1);set(0);bool a=t->pause;run(810000);P=-1;run(3000);bool still=P==-1;set(1);set(0);bool b=t->pause;run(810000);P=-1;run(3000);b|=P==-1;n++;bool ok=a&&!b&&still;bad+=!ok;if(!ok||!first)printf("%-4s %-13s %-9s stops the game, again: goes on\n",ok?"ok":"BAD",how,i.name);}
    else{set(1);look(how,i.name,p,s);set(0);}}}
  { // every reset ends a pause; the button held or pressed during it does not start one, a press after it does
   auto pad=[&](int on){t->joystick_0=on<<10;run(20);};auto rst=[&](int on){t->reset=on;run(20);};auto is=[&](const char*what,bool ok){n++;bad+=!ok;if(!ok||!first)printf("%-4s %s\n",ok?"ok":"BAD",what);};
   pad(1);pad(0);bool a=t->pause;rst(1);bool b=t->pause;rst(0);is("a reset ends the pause",a&&!b&&!t->pause);P=-1;run(3000);is("the game runs after it",P!=-1);
   pad(1);rst(1);rst(0);is("Pause held through a reset: no pause",!t->pause);pad(0);
   rst(1);pad(1);pad(0);pad(1);rst(0);is("Pause pressed during a reset: no pause",!t->pause);pad(0);
   pad(1);pad(0);a=t->pause;pad(1);pad(0);is("Pause after a reset: stops, again: goes on",a&&!t->pause);}
  look("","all let go",0xffcf,0xffff);delete t;}
 printf("%d checks on both memory maps, %d bad\n",n,bad);return bad!=0;}
