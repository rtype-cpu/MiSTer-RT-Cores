// move_tb changes seed : random new H/V Positions at random moments. Every line one whole sync pulse, every picture one of three whole lines, taken over at one point, no sync near it
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <random>
int main(int c, char **a) {
	auto *t = new Vvideo_timing; int n = atoi(a[1]); std::mt19937 g(atoi(a[2])); long clk = 0, hr = 0, vr = 0, bad = 0, lines = 0, pics = 0, odd = 0, near = 1 << 30, moved = 0, ls = 0, lh = 0, inblank = 0; bool ph = 0, pv = 0; int vlen = 0, perline = 0, perpic = 0;
	auto tick = [&]() { bool le = t->line_end; int v0 = t->v; t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++; bool h = t->hsync, v = t->vsync;
		if (h && !ph) { hr = clk; perline++; lines++; } if (!h && ph && clk - hr != 224) { bad++; if (clk > 3060) printf("line pulse of %ld at %ld\n", clk - hr, clk); }
		if (v && !pv) { vr = clk; perpic++; pics++; } if (!v && pv && clk - vr != 9180) { bool shift = false; bad++; printf("picture pulse of %ld at %ld\n", clk - vr, clk); }
		if ((h && !t->hblank) || (v && !t->vblank)) inblank++;
		if (le) { if (perline != 1 && clk > 6200) { bad++; printf("%d line pulses in line %d\n", perline, v0); } perline = 0; if (v0 == 261 - 133) { if (perpic != 1 && clk > 802000 * 2) { bad++; printf("%d picture pulses\n", perpic); } perpic = 0; } }
		ph = h; pv = v; };
	for (int i = 0; i < 802000; i++) tick(); bad = 0;
	for (int i = 0; i < n; i++) { int q = g() & 255; t->h_adj = q & 15; t->v_adj = q >> 4; long w = i % 3 == 0 ? 1 + g() % 3000 : 1 + g() % 1600000; for (long k = 0; k < w; k++) tick(); }
	printf("%d changes in %ld pictures, %ld lines: %ld faults, %ld clocks of sync in the picture\n", n, pics, lines, bad, inblank); return 0;
}
