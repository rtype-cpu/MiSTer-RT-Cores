// A player that sees the particles: it reads their places from the list of lines and moves the ball around them.  env START: which starting level (0..4), PLAN: 0 all together, 1 one after the other
#include <map>
struct thing{ double x,y; unsigned shape,color; };
static unsigned vm(int i){ return B(vram__DOT__mem)[i&4095]; }
static void t_osd(bool on){ t->osd=on; }
static double pxx(){ return (short)mem(0x1b678); }  static double pyy(){ return (short)mem(0x1b69a); }
static std::map<unsigned,int> texts;   // letters on the screen
static std::vector<thing> things(){   // what is drawn with "016" (beam to the middle) before it
	std::vector<thing> r; std::vector<int> st; int pc=0; double x=0,y=0; bool fresh=false; unsigned col=0; texts.clear(); auto s=[](unsigned v){ v&=4095; return v&2048?(int)v-4096:(int)v; };
	for(int i=0;i<6000;i++){ unsigned w=B(vram__DOT__mem)[pc&4095]; int at=pc; pc=(pc+1)&4095;
		switch(w>>13){ case 0:{ unsigned q=B(vram__DOT__mem)[pc]; pc=(pc+1)&4095; if(fresh&&!(q>>12)){ x=s(q); y=s(w); } if(q>>12) fresh=false; break; } case 1: return r; case 3: if(!(w&0x1000)) col=w&15; break; case 4: fresh=true; x=y=0; break;
			case 5: { unsigned d=w&4095; if(d>=0x800&&d<0xa00) texts[d]++; if(d!=0x16&&fresh&&(x||y)&&at>0x100&&at<0x600){ r.push_back({x,y,d,col}); fresh=false; } st.push_back(pc); pc=d; break; } case 6: if(st.empty()) return r; pc=st.back(); st.pop_back(); break; case 7: { int d=w&4095; if(d==0) return r; pc=d; break; } default: break; }
	}
	return r; }
static void go(double x,double y){ x=std::max(-1080.,std::min(1080.,x)); y=std::max(-1680.,std::min(1680.,y)); double dx=(x-pxx())/12,dy=(y-pyy())/12; ball((int)std::lround(dx*4*.8),(int)std::lround(dy*4*.8)); }
struct plan{ bool on=false; double cx,cy,r,a0,t0,per; int n; } P; static double lastsay=0,busy=0; static unsigned lastscore=0; static int turn=1;
static bool finished=false; static double quietat=0,overat=0; static int stage=0; static bool ran=false;
static void press1(int b,bool on){ if(on) joy|=1u<<b; else joy&=~(1u<<b); buttons(); }
static void after(double t){   // the game is over with a score for the table: "1 player: draw", draw, "2 players: done", circle the letters, then open the menu
	double k=t-overat; auto at=[&](double x){ return k>=x&&k<x+.02; }; static const char*N[]={"start 1 pressed","drawing","start 2 pressed","letters","menu opened","menu closed","end"}; static const double T[]={0,.3,8,8.3,34,37,38};
	(void)at; if(stage<7&&k>=T[stage]){ printf("%.2f s: %s\n",t,N[stage]); switch(stage){ case 0: press1(4,true); break; case 1: press1(4,false); break; case 2: press1(5,true); break; case 3: press1(5,false); break; case 4: t_osd(true); break; case 5: t_osd(false); break; case 6: finished=true; } stage++; }
	if(k<34) go(340*sin(k/3.1*2*M_PI)+128*cos(k/.75*2*M_PI),430*cos(k/4.7*2*M_PI)+128*sin(k/.75*2*M_PI));
}
static void player(){
	if(overat>0){ if(floor(now()*2)!=floor((now()-.02)*2)){ things(); printf("%.2f s: score %u, at %.0f %.0f, letters",now(),mem(0x1be38),pxx(),pyy()); for(auto&k:texts) printf(" %03X*%d",k.first,k.second); printf("\n"); } after(now()); return; }
	static int start=getenv("START")?atoi(getenv("START")):0,mode=getenv("PLAN")?atoi(getenv("PLAN")):0; double t=now(); auto O=things(); unsigned sc=mem(0x1be38); 
	bool choose=!O.empty(); for(auto&o:O) if(o.shape!=0x9e2||fabs(o.y+400)>5) choose=false;
	if(t>=lastsay){ lastsay=floor(t)+1; printf("%.2f s: score %u, lives %u, at %.0f %.0f, choose %d, things %zu:",t,sc,mem(0x1be3a),pxx(),pyy(),choose,O.size()); for(auto&o:O) printf(" %03X/%u(%.0f,%.0f)",o.shape,o.color,o.x,o.y); printf("\n"); fflush(stdout); }
	if(!choose&&!O.empty()&&mem(0x1be3a)<10) ran=true;
	bool alive=false; for(auto&o:O) if(o.shape==0xb99||(o.shape>=0xa20&&o.shape<0xf00)) alive=true; if(alive||choose||!ran) quietat=t; else if(t>quietat+12){ overat=t; printf("%.2f s: game over, score %u\n",t,sc); return; }
	if(P.on){ double k=(t-P.t0)/P.per; if(k>1.2){ P.on=false; busy=t+.15; } else {
			if(!choose&&O.size()&&P.n<(int)O.size()+0){ }
			double a=P.a0+turn*k*2*M_PI; go(P.cx+P.r*cos(a),P.cy+P.r*sin(a)); return; } }
	if(t<busy) return;
	double cx,cy,r; if(choose){ cx=-404+200*start; cy=-400; r=85; }
	else { std::vector<thing> D; for(auto&o:O) if(o.shape==0xb99) D.push_back(o); if(D.empty()) return;
		auto clear=[&](double X,double Y,double R){ double m=1e9; for(auto&o:O) m=std::min(m,fabs(hypot(o.x-X,o.y-Y)-R)); return m; };
		double best=-1; cx=cy=r=0; for(auto&o:D) for(double R=110;R<900;R+=30) for(int k=0;k<9;k++){ double X=o.x+(k%3-1)*R*.4,Y=o.y+(k/3-1)*R*.4; if(fabs(X)+R>1080||fabs(Y)+R>1680) continue; int in=0; for(auto&q:D) if(hypot(q.x-X,q.y-Y)<R) in++; if(!in) continue; double m=clear(X,Y,R); if(m<75) continue; double v=(mode==0?in*200:0)+std::min(m,200.)-R*.1; if(v>best){ best=v; cx=X; cy=Y; r=R; } }
		if(best<0){ double b=-1,bx=0,by=0; for(int k=0;k<17;k++){ double X=pxx()+(k<16?220*cos(k*M_PI/8):0),Y=pyy()+(k<16?220*sin(k*M_PI/8):0); if(fabs(X)>1080||fabs(Y)>1680) continue; double m=1e9; for(auto&o:O) m=std::min(m,hypot(o.x-X,o.y-Y)); if(m>b){ b=m; bx=X; by=Y; } } go(bx,by); return; } }
	double a=atan2(pyy()-cy,pxx()-cx),d=hypot(pxx()-cx,pyy()-cy); double tx=cx+r*cos(a),ty=cy+r*sin(a);
	if(fabs(d-r)>60){ // the way there: straight, or around what is in it
		double x0=pxx(),y0=pyy(); double L=hypot(tx-x0,ty-y0),q=std::min(1.,220/L),bx=0,by=0,bb=-1e9; for(int k=0;k<16;k++){ double e=k*M_PI/8,X=x0+std::min(220.,L)*cos(e),Y=y0+std::min(220.,L)*sin(e); double m=1e9; for(auto&o:O){ for(double f=.25;f<=1;f+=.25) m=std::min(m,hypot(o.x-(x0+(X-x0)*f),o.y-(y0+(Y-y0)*f))); } double v=-hypot(X-tx,Y-ty)-(m<130?(130-m)*20:0); if(v>bb){ bb=v; bx=X; by=Y; } } (void)q; go(bx,by); return; }
	P={true,cx,cy,r,a,t,std::max(.55,2*M_PI*r/7000),(int)O.size()};
}
