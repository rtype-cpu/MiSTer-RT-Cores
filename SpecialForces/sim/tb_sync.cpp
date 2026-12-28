// tb_sync.cpp : every H and V position, then changes at random moments: the sync pulses must always be the same
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
int main() {
	auto *t = new Vvideo_timing; long n = 0, hs = -1, vs = -1; bool oh = 0, ov = 0, ob = 0, ovb = 0; std::map<long, long> hw, hp, vw, vp, fp, fl; long bad = 0;
	int lines = 0, dots = 0, since = 1000000, hold = 0;
	auto dot = [&] { t->ce_pix = 1; t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++;
		if (t->hsync && !oh) { if (hs >= 0) hp[n - hs]++; hs = n; } if (!t->hsync && oh) hw[n - hs]++;
		if (t->vsync && !ov) { if (vs >= 0) vp[n - vs]++; vs = n; } if (!t->vsync && ov) vw[n - vs]++;
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) bad++;
		if (!t->hblank && !t->vblank) dots++; if (t->vblank && !ovb) { fp[dots]++; dots = 0; }
		oh = t->hsync; ov = t->vsync; ovb = t->vblank; };
	auto show = [&](const char *q, std::map<long, long> &m, double u) { printf("  %s:", q); for (auto &x : m) printf(" %ld x %ld (%.3f us)", x.first, x.second, x.first / 6.144); printf("\n"); };
	auto all = [&](const char *s) { printf("%s, sync inside the picture: %ld dots\n", s, bad); show("line", hp, 1); show("hsync", hw, 1); show("frame", vp, 1); show("vsync", vw, 1); show("dots shown per frame", fp, 1); hw.clear(); hp.clear(); vw.clear(); vp.clear(); fp.clear(); };
	const long F = 384 * 264; for (int i = 0; i < 2 * F; i++) dot(); hs = vs = -1; hw.clear(); hp.clear(); vw.clear(); vp.clear(); fp.clear();
	int seen = 0;
	for (int h = 0; h < 16; h++) for (int v = 0; v < 16; v++) { t->h_adj = h; t->v_adj = v; for (int i = 0; i < 2 * F; i++) dot(); hs = vs = -1; std::map<long,long> z; for (int i = 0; i < 3 * F; i++) dot(); hs = vs = -1; seen++; }
	printf("%d positions, 5 frames each\n", seen); all("every position");
	srand(1); for (int k = 0; k < 1000; k++) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; int m = rand() % (2 * F); for (int i = 0; i < m; i++) dot(); } all("1000 changes at random moments");
}
