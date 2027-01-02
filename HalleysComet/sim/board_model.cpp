// functional model of the Halley board's picture circuit, from MAME write traces
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <cmath>
typedef unsigned char u8;
u8 lo[65536],hi[65536],sl[4096],pal[32]; u8 v[2][256][256]; u8 r[256];
int lev(u8 p){static const double R[8]={30,160,180,240,360,510,820,1800};double g=0,all=0;for(int k=0;k<8;k++){all+=1/R[k];if(!(p>>k&1))g+=1/R[k];}double G=1/180.;double V=G/(G+g),m=G/(G+all);return lrint(255*(V-m)/(1-m));}
const u8 prom[32]={0,0,0,0,0xc5,0x0b,0xf3,0x17,0xfd,0xcf,0x1f,0xef,0xdf,0xbf,0x7f,0xff,0,0,0,0,1,0x61,0x29,0x26,0x0b,0xf5,0xe2,0x17,0x57,0xfb,0xcf,0xf7};
void blit(int s,u8*b){
  int mode=b[5],col=b[6],code=b[7],y=b[8],x=b[9],h=b[10],w=b[11]+1; if(!h)return;
  int s1=b[12]<<8|b[13],s2=b[14]<<8|b[15]; int bank=((code&0x40)|(col&0x80))<<8;
  int P=code>>7,dis=code&15; bool raw=code&16; bool on=mode&4,skip=mode&1;
  bool my=mode&16,mx=mode&8; if(!on&&!skip){} 
  if(!raw){ if(my)y-=h-1; if(mx)x-=w-1; }
  bool rev=(s1|s2)&0x8000,still=(s1|s2)&0x4000; bool r1=s1>>15,r2=s2>>15,i1=s1>>14&1,i2=s2>>14&1;
  long base=0; bool fx=mx^rev,fy=my^rev; if(rev)base-=(long)w*h-8;
  for(int j=0;j<h;j++)for(int i=0;i<w;i++){
    long o=base+(fy?(h-1-j):j)*(long)w+(fx?w-1-i:i); long oa,ob;
    if(raw){ long q=(long)j*w+i; oa=i1?(q&7):r1?-(q&~7L)+(q&7):q; ob=i2?(q&7):r2?-(q&~7L)+(q&7):q; }
    else { oa=ob=still?(o&7):o; }
    int aa=(bank+(s1&0x3fff)+(oa>>3))&0xffff,ab=(bank+(s2&0x3fff)+(ob>>3))&0xffff; int ka=oa&7,kb=ob&7;
    int ahi=hi[aa]>>ka&1,alo=lo[aa]>>ka&1,bhi=hi[ab]>>kb&1,blo=lo[ab]>>kb&1;
    // exchange: c1 HH, c0 HL, c3 LH, c2 LL
    int p=(col&2?blo:bhi)<<3|(col&1?alo:ahi)<<2|(col&8?bhi:blo)<<1|(col&4?ahi:alo);
    bool nz=ahi|alo|bhi|blo; int xx=x+i,yy=y+j;
    if(!raw){ if(xx<0||xx>255||yy<8||yy>247)continue; } xx&=255;yy&=255;
    if(skip&&!nz)continue; int d=on?p:0;
    u8&t=v[P][yy][xx]; int en=~dis&15; t=(t&~en)|(d&en);
  }
}
int main(int c,char**a){ // rom trace outdir every from to
  std::vector<u8> rom(0x34000);FILE*f=fopen(a[1],"rb");fread(rom.data(),1,rom.size(),f);fclose(f);
  for(int i=0;i<65536;i++){lo[(~i)&0xffff]=rom[0x10000+i];hi[(~i)&0xffff]=rom[0x20000+i];}
  f=fopen(a[2],"r");std::string out=a[3];int every=atoi(a[4]),from=atoi(a[5]),to=atoi(a[6]);int swapH=c>7?atoi(a[7]):0,win=c>8?atoi(a[8]):1;
  char l[99];int fr=0;
  while(fgets(l,99,f)){unsigned A,D,pc;int n;
    if(sscanf(l,"W %x %x %x",&A,&D,&pc)==3){ if(A<0x1000){sl[A]=D; if((A&15)==0){int s=A>>4;u8 b[16];memcpy(b,sl+A,16);
        if(s<0xf4&&(s&1))memcpy(sl+A-16,sl+A,16); blit(s,b);} } else if(A>=0xffc0)pal[A&31]=D; else if(A>=0xff80)r[A&255]=D; }
    else if(sscanf(l,"F %d",&n)==1){fr=n; if(n>to)break; if(n>=from&&n%every==0){
      u8 a0=~r[0xa0],a1=~r[0xa1];char nm[300];sprintf(nm,"%s/h%05d.ppm",out.c_str(),n);FILE*o=fopen(nm,"wb");bool RAW=getenv("RAW");if(!RAW)fprintf(o,"P6 256 240 255\n");
      for(int y=8;y<248;y++){ u8 line[4][256];memset(line,0,sizeof line);u8 colr[4],oc=0,mask=0;
        for(int P=0;P<2;P++)for(int H=0;H<2;H++){ int sy=H?r[0x8e]:r[0xa2];int t=(y-sy)&255;int row=(H^swapH?0xf8:0)+(t>>5),xb=(t&31)*8; u8 L[4]={0,0,0,0};
          for(int k=0;k<8;k++)for(int q=0;q<4;q++)L[q]|=(v[P][row][xb+k]>>q&1)<<k;
          for(int k=0;k<8;k++)if(L[3]>>k&1)line[P*2+(H?0:1)][(L[2]+k)&255]=1;   // order RJH RJL XJH XJL
          colr[P*2+(H?0:1)]=L[1]; if(H){if(P)mask=L[0];else oc=L[0];} }
        for(int x=0;x<256;x++){int R=v[0][y][x],X=v[1][y][x]; int J[4];for(int k=0;k<4;k++){int sx=k<2?r[0xa3]:r[0x9a];J[k]=line[k][(x-sx)&255];}
          bool om=(a0&1)&&!(a0&0x80)&&(mask>>((x>>5)&7)&1);
          int in[8]={om,J[3],J[2],J[1],J[0],win&&(a0&4)&&x>=128,X!=0,R!=0};
          int top[8]={om,J[3],J[2],J[1],J[0],R!=0,(X&8)!=0,(R&8)!=0};
          int s=-1;for(int k=7;k>=0&&s<0;k--)if(!(a1>>k&1)&&top[k])s=k; for(int k=7;k>=0&&s<0;k--)if(in[k])s=k;
          int cc; switch(s){case 7:case 5:cc=pal[R];break;case 6:cc=pal[16+X];break;case 4:cc=colr[0];break;case 3:cc=colr[1];break;case 2:cc=colr[2];break;case 1:cc=colr[3];break;case 0:cc=oc;break;default:cc=pal[16+X];}
          if(RAW){fputc(cc,o);continue;} int I=cc>>6;u8 g[3]={(u8)lev(prom[(a0>>5&1)*16+((cc>>4&3)<<2)+I]),(u8)lev(prom[(a0>>4&1)*16+((cc>>2&3)<<2)+I]),(u8)lev(prom[(a0>>3&1)*16+((cc&3)<<2)+I])};fwrite(g,1,3,o);}
      } fclose(o);} }
  }
}
