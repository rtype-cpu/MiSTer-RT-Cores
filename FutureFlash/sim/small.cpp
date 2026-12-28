#include "Vsmall_top.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <string>
Vsmall_top t; int bad=0,n=0;
void ck(const std::string&s,bool ok){n++; if(!ok){bad++; printf("FAIL %s\n",s.c_str());}}
void clk(){t.clk=0;t.eval();t.clk=1;t.eval();}
int s10(int v){return v&512?v-1024:v;}
struct M{int c0,c1,dx0,dy0,dx1,dy1;};
M run(int frames,bool fr=true){M m{};for(int f=0;f<frames;f++)for(int i=0;i<20;i++){t.frame=fr&&i==0;clk();if(t.add0){m.c0++;m.dx0+=s10(t.dx0);m.dy0+=s10(t.dy0);}if(t.add1){m.c1++;m.dx1+=s10(t.dx1);m.dy1+=s10(t.dy1);}}return m;}
void rst(){t.reset=1;clk();t.reset=0;}
int main(){
 // picture: 360 x 274, picture 256 x 224
 std::vector<unsigned char> prev,cur,out; 
 for(int flip=0;flip<2;flip++){ t.flip=flip; long df=0; int cnt=0;
  for(int f=0;f<5;f++){ cur.assign(256*224,0); for(auto&c:cur)c=rand(); out.clear();
   for(int y=0;y<274;y++)for(int x=0;x<360;x++){ t.px=x;t.py=y&255;t.hbi=x>=256;t.vbi=y>=224;t.hsi=x>=290&&x<316;t.vsi=y>=248&&y<252;t.rgb_in=(x<256&&y<224)?cur[y*256+x]:0;
     for(int k=0;k<6;k++){t.ce=k==5;clk();} if(!t.hb&&!t.vb)out.push_back(t.rgb); else df+=t.rgb!=0; if(t.hs!=t.hsi||t.vs!=t.vsi)df++; }
   if(out.size()!=256*224)df+=100000; else if(f>1){cnt++;for(int i=0;i<256*224;i++)df+=out[i]!=(flip?prev[256*224-1-i]:cur[i]);} prev=cur; }
  printf("flip %d: %d pictures, %ld wrong pixels\n",flip,cnt,df); ck("flip",df==0); }
 rst();
 // buttons: joystick bit -> board switch bit (active low)
 struct B{int pad,bit,up,ck;}; B b[]={{0,4,0,0},{0,5,2,2},{0,6,3,3},{0,7,6,6},{0,8,4,4},{0,9,7,7},{1,4,0,1},{1,5,3,3},{1,6,3,3},{1,7,4,4},{1,8,4,4},{1,9,7,7}};
 for(auto&x:b)for(int c=0;c<2;c++){t.cocktail=c;t.joy0=x.pad?0:1<<x.bit;t.joy1=x.pad?1<<x.bit:0;t.eval();int got=~t.sw&255;int want=1<<(c?x.ck:x.up); if(x.pad==1&&x.bit==4&&!c)want=3; 
   ck("button pad"+std::to_string(x.pad)+" bit"+std::to_string(x.bit)+" cocktail"+std::to_string(c)+" got "+std::to_string(got),got==want);}
 t.joy0=t.joy1=0;t.cocktail=0;t.test=1;t.eval();ck("test",(~t.sw&255)==32);t.test=0;
 // directions
 for(int c=0;c<2;c++)for(int p=0;p<2;p++)for(int d=0;d<4;d++){t.cocktail=c;rst();t.joy0=p?0:1<<d;t.joy1=p?1<<d:0;M m=run(30);
   int X=d==0?1:d==1?-1:0,Y=d==2?1:d==3?-1:0; int x0=(m.dx0>0)-(m.dx0<0),y0=(m.dy0>0)-(m.dy0<0),x1=(m.dx1>0)-(m.dx1<0),y1=(m.dy1>0)-(m.dy1<0);
   bool m0=p==0||!c; bool m1=p==1; ck("dir",x0==(m0?X:0)&&y0==(m0?Y:0)&&x1==(m1?X:0)&&y1==(m1?Y:0)&&m.c0==30&&m.c1==30); if(!c&&!p&&!d)printf("stick right, 30 frames: %d steps\n",m.dx0);}
 t.joy0=t.joy1=0;
 for(int s=0;s<4;s++){t.ss=s;rst();t.joy0=1;M m=run(60);t.joy0=0;printf("stick speed %d: %d steps in 60 frames\n",s,m.dx0);} t.ss=0;
 // analog: full right, full left, dead zone
 t.cocktail=1;rst();t.ana0=0x007f;M m=run(10);ck("ana right",m.dx0>0&&m.dy0==0&&m.dx1==0);printf("analog full right: %d in 10 frames\n",m.dx0);
 t.ana0=0x0080;m=run(10);ck("ana left",m.dx0<0&&m.dy0==0);t.ana0=0x7f00;m=run(10);ck("ana down",m.dy0>0&&m.dx0==0);t.ana0=0x0a0a;m=run(10);ck("dead",m.dx0==0&&m.dy0==0);t.ana0=0;
 // mouse: hps_io gives bit 24 toggling, [15:8] X with sign [4], [23:16] Y (up positive) with sign [5]
 int mv[]={1,-1,5,-5,120,-200,255,-256}; for(int s=0;s<4;s++)for(int v:mv){t.bs=s;t.mouse=((t.mouse^(1u<<24))&(1u<<24))|((v&255)<<8)|((v<0)<<4);m=run(2,false);
   int w=s==0?v:s==1?(abs(v)==1?v:v/2):s==2?v*2:(v>120?480:v<-120?-480:v*4); if(s==2&&abs(v)>255)w=-512; ck("mouse s"+std::to_string(s)+" v"+std::to_string(v)+" got "+std::to_string(m.dx0)+" n"+std::to_string(m.c0),m.c0==1&&m.dx0==w&&m.dy0==0);}
 t.bs=0;t.mouse=((t.mouse^(1u<<24))&(1u<<24))|(7<<16);m=run(2,false);ck("mouse up",m.dy0==-7);
 printf("%d checks, %d failed\n",n,bad);return bad!=0;}
