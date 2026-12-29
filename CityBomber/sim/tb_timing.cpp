// Every H and V position: the sync pulses must keep their length, distance and stay in the blanking, also while the setting changes.
#include "Vvideo_timing.h"
#include <cstdio>
#include <cstdlib>
#include <map>
int main() {
	auto *t = new Vvideo_timing; long n = 0, lh = -1, lv = -1, uh = 0, uv = 0; bool ph = 0, pv = 0; long bad = 0, inpic = 0;
	std::map<long, long> hp, hw, vp, vw, hp2, hw2, vp2, vw2; bool change = false; long vis = 0; std::map<long, long> area;
	auto dot = [&]() { t->ce_pix = 1; t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++;
		if (t->hsync && !ph) { if (lh >= 0) (change ? hp2 : hp)[n - lh]++; lh = n; uh = n; } if (!t->hsync && ph) (change ? hw2 : hw)[n - uh]++;
		if (t->vsync && !pv) { if (lv >= 0) { (change ? vp2 : vp)[n - lv]++; if (!change) area[vis]++; } vis = 0; lv = n; uv = n; } if (!t->vsync && pv) (change ? vw2 : vw)[n - uv]++;
		vis += !t->hblank && !t->vblank; if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) inpic++; ph = t->hsync; pv = t->vsync; };
	for (int s = 0; s < 256; s++) { int v = (s >> 4) - 8, h = (v & 1 ? 15 - (s & 15) : s & 15) - 8; t->h_adj = h & 15; t->v_adj = v & 15; change = true; for (long i = 0; i < (s ? 2 : 10) * 384 * 264; i++) dot(); change = false; for (long i = 0; i < 2 * 384 * 264; i++) dot(); }
	change = true; srand(1); for (int k = 0; k < 4000; k++) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; long w = rand() % 20000; for (long i = 0; i < w; i++) dot(); }
	auto show = [](const char *s, std::map<long, long> &m) { printf("%s", s); int k = 0; for (auto &q : m) if (k++ < 12) printf(" %ld x%ld", q.first, q.second); printf("\n"); };
	show("line length", hp); show("line sync", hw); show("picture length", vp); show("picture sync", vw); show("visible dots", area); printf("sync inside the picture: %ld dots\n", inpic);
	show("while changing: line length", hp2); show("line sync", hw2); show("picture length", vp2); show("picture sync", vw2);
}
