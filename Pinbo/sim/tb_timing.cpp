// Every H and V position, also changed while running at any moment: line, picture and pulse lengths
#include "Vvideo_timing.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
int main() {
	int bad = 0;
	for (int lasso = 0; lasso < 2; lasso++) {
		std::map<std::string, std::map<long, long>> m; auto *t = new Vvideo_timing; t->lasso = lasso; long clk = 0, lh = 0, lv = 0; int ph = 0, pv = 0, pb = 0; std::map<int, int> hp, vp;
		long visible = 0, lines = 0, frames = 0; bool live = false; int seen = 0; long nh = 0, nv = 0, dots = 0; long lastb = 0, vline = 0;
		auto run = [&](long n) { for (long i = 0; i < n; i++) {
			t->clk = 1; t->eval(); t->clk = 0; t->eval(); clk++;
			if (t->hsync && !ph) { if (lh) m["line"][clk - lh]++; lh = clk; if (!live) hp[(clk - lastb) / 8]++; vline++; }
			if (!t->hsync && ph && lh) m["hsync"][clk - lh]++;
			if (t->vsync && !pv) { if (lv) m["picture"][clk - lv]++; lv = clk; if (t->hsync != 1) m["vsync away from hsync"][1]++; if (!live) vp[(vline)]++; }
			if (!t->vsync && pv && lv) m["vsync"][clk - lv]++;
			if (t->hblank && !pb) lastb = clk;
			if (!t->vblank) vline = 0;
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) m["sync in the picture"][1]++;
			if (t->hsync && !ph) nh++; if (t->vsync && !pv) nv++; if (t->ce_pix && !t->hblank && !t->vblank) dots++;
			ph = t->hsync; pv = t->vsync; pb = t->hblank; } };
		long F = lasso ? 783360 : 811008;
		run(F); m.clear(); hp.clear(); vp.clear(); lh = lv = 0;       // the first picture after power-on
		for (int k = 0; k < 16; k++) { t->h_adj = k; t->v_adj = k; run(F * 2); }
		printf("%s: positions seen H %zu, V %zu\n", lasso ? "Lasso" : "Pinbo", hp.size(), vp.size());
		if (hp.size() != 16 || vp.size() != 16) bad = 1;
		auto show = [&](const char *w) { printf(" %s:", w); for (auto &x : m) { printf(" %s", x.first.c_str()); for (auto &y : x.second) printf(" %ld x%ld", y.first, y.second); printf(";"); } printf("\n"); };
		show("each value"); m.clear(); lh = lv = 0; live = true; srand(1); nh = nv = dots = 0; long c0 = clk;
		for (int k = 0; k < 1000; k++) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; run(rand() % (2 * F)); }
		show("changed at 1000 random moments"); printf(" 1000 changes in %ld clocks = %.1f pictures: %ld hsync, %ld vsync, %ld visible dots (%.1f pictures of 57344)\n", clk - c0, double(clk - c0) / F, nh, nv, dots, dots / 57344.0);
	}
	return bad;
}
