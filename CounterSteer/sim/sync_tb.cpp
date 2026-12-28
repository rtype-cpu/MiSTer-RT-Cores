// sync_tb n: H and V Position get random values at n random moments. Every sync pulse has to stay whole.
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <random>
int main(int c, char **v) {
	long N = c > 1 ? atol(v[1]) : 1000; auto *t = new Vvideo_timing; std::mt19937 r(1227); long ck = 0, next = 4000000, done = 0, inpulse = 0, bad = 0, hn = 0, vn = 0, fn = 0, vsf = 0;
	long hs = 0, vs = 0, hmin = 1 << 30, hmax = 0, vmin = 1 << 30, vmax = 0; bool ph = 0, pv = 0; long hw0 = 1 << 30, hw1 = 0, vw0 = 1 << 30, vw1 = 0;
	auto lo = [](long &a, long x) { if (x < a) a = x; }; auto hi = [](long &a, long x) { if (x > a) a = x; };
	while (done < N || ck < next + 2000000) {
		if (ck == next && done < N) { inpulse += t->hsync || t->vsync; int w = r() % 3; if (w != 1) t->h_adj = r() & 15; if (w != 0) t->v_adj = r() & 15; done++; next += 1 + r() % 3000000; }
		t->ce_pix = (ck & 7) == 7; t->clk = 0; t->eval(); bool fe = t->frame_end; t->clk = 1; t->eval(); ck++;
		if (fe) { if (fn > 1 && vsf != 1) { bad++; printf("picture %ld has %ld picture syncs\n", fn, vsf); } fn++; vsf = 0; }
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) bad++;
		if (t->hsync && !ph) { if (hs) { lo(hmin, ck - hs); hi(hmax, ck - hs); } hs = ck; }
		if (!t->hsync && ph) { lo(hw0, ck - hs); hi(hw1, ck - hs); hn++; }
		if (t->vsync && !pv) { if (vs) { lo(vmin, ck - vs); hi(vmax, ck - vs); } vs = ck; vsf++; }
		if (!t->vsync && pv) { lo(vw0, ck - vs); hi(vw1, ck - vs); vn++; }
		ph = t->hsync; pv = t->vsync;
	}
	printf("%ld changes at random moments, %ld of them during a sync pulse; %ld pictures\n%ld line syncs, all %.3f-%.3f pixels long, %.3f-%.3f pixels apart\n%ld picture syncs, all %.4f-%.4f lines long, %.3f-%.3f lines apart, one in every picture\nfaults: %ld\n",
		done, inpulse, fn, hn, hw0 / 8., hw1 / 8., hmin / 8., hmax / 8., vn, vw0 / 3072., vw1 / 3072., vmin / 3072., vmax / 3072., bad);
}
