// tb_controls.cpp : each switch of each stick, alone, must reach its own lines of the ports and no others
#include "Vcontrols.h"
#include "verilated.h"
#include <cstdio>
int main() {
	auto *t = new Vcontrols; int bad = 0; const char *nm[16] = {"right","left","down","up","button 1","button 2","start 1","start 2","coin 1","coin 2","service","pause","test","-","-","-"};
	const int want[16][3] = {{1,1,0},{2,2,0},{8,8,0},{4,4,0},{0,32,4},{0,16,8},{0,32,4},{0,16,8},{0,0,0},{0,0,0},{0,0,0},{0,0,0},{0,0,1},{0,0,0},{0,0,0},{0,0,0}};
	for (int s = 0; s < 2; s++) for (int b = 0; b < 16; b++) { t->joy_0 = s ? 0 : 1 << b; t->joy_1 = s ? 1 << b : 0; t->eval();
		bool ok = t->in0 == want[b][0] && t->in1 == want[b][1] && t->in2 == (want[b][2] | 0x40) && t->pause == (b == 11) && t->coin == (b >= 8 && b < 11 ? 1 << (b - 8) : 0); bad += !ok; if (!ok || (b >= 8 && b < 11)) printf("stick %d %s: %02x %02x %02x coin %d %s\n", s + 1, nm[b], t->in0, t->in1, t->in2, t->coin, ok ? "right" : "WRONG"); }
	printf("%d wrong\n", bad);
}
