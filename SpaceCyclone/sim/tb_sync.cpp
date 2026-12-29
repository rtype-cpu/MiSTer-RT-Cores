// Every H and V Position with every picture length, still and changed at random moments. Lengths are in clocks.
#include "Vvideo_timing.h"
#include <cstdio>
#include <map>
#include <random>
static Vvideo_timing *t; static long now = 0;
struct Check {
	std::map<long, long> hw, hp, vw, vp, dots, shown, lines, left, right; long over = 0;
	long hs = -1, vs = -1, hb = -1, n = 0, l = 0, hend = -1; bool on = false;
	void add(Check &o) {
		std::map<long, long> Check::*all[] = {&Check::hw, &Check::hp, &Check::vw, &Check::vp, &Check::dots, &Check::shown, &Check::lines, &Check::left, &Check::right};
		for (auto k : all) for (auto &i : o.*k) (this->*k)[i.first] += i.second;
		over += o.over;
	}
	void clear() { *this = Check(); }
	void print(const char *name) {
		printf("%s\n", name);
		auto p = [](const char *k, std::map<long, long> &m) { long c = 0; for (auto &i : m) c += i.second; printf("  %-34s %8ld:", k, c); if (m.size() < 7) for (auto &i : m) printf(" %ld (%ld x)", i.first, i.second); else printf(" %ld to %ld", m.begin()->first, m.rbegin()->first); printf("\n"); };
		p("hsync length", hw); p("hsync to hsync", hp); p("vsync length", vw); p("vsync to vsync", vp); p("dots in a line", dots); p("length of these dots", shown); p("lines in a picture", lines); p("end of dots to hsync", right); p("hsync to first dot", left);
		printf("  sync while dots are shown: %ld\n", over);
	}
} c;
static void tick()
{
	static int div = 0; static bool ohs = false, ovs = false, ohb = false, ovb = false; static long end = -1;
	t->ce = div == 7; t->clk = 0; t->eval();
	bool px = t->ce_pix, hb = t->hblank, vb = t->vblank; if (px && !hb && !vb) c.n++;
	t->clk = 1; t->eval(); div = (div + 1) & 7; now++;
	bool hs = t->hsync, vs = t->vsync; hb = t->hblank; vb = t->vblank;
	if (hs && !ohs) { if (c.hs >= 0) c.hp[now - c.hs]++; c.hs = now; if (end >= 0 && c.on) c.right[now - end]++; }
	if (!hs && ohs) { if (c.hs >= 0) c.hw[now - c.hs]++; c.hend = now; }
	if (vs && !ovs) { if (c.vs >= 0) c.vp[now - c.vs]++; c.vs = now; }
	if (!vs && ovs && c.vs >= 0) c.vw[now - c.vs]++;
	if (!hb && ohb) { c.hb = now; if (c.hend >= 0) c.left[now - c.hend]++; if (!vb) c.n = 0; }
	if (hb && !ohb) { end = now; if (c.hb >= 0) { c.shown[now - c.hb]++; if (!vb) { c.dots[c.n]++; c.l++; } } }
	if (vb && !ovb) { if (c.on) c.lines[c.l]++; c.l = 0; }
	if (!vb && ovb) { c.on = true; c.l = 0; }
	c.over += (hs && !hb) || (vs && !vb);
	ohs = hs; ovs = vs; ohb = hb; ovb = vb;
}
int main()
{
	const long F = 320 * 262 * 8; t = new Vvideo_timing; t->as_mame = 0;
	for (int m = 0; m < 3; m++) {
		t->shorter = m; Check sum;
		for (int a = 0; a < 256; a++) {
			t->h_adj = a & 15; t->v_adj = a >> 4; for (long i = 0; i < F + F / 8; i++) tick();   // taken over by now
			c.clear(); for (long i = 0; i < 3 * F; i++) tick();
			sum.add(c);
		}
		c = sum;
		char s[60]; sprintf(s, "shorter=%d, all 256 positions", m); c.print(s);
	}
	std::mt19937 r(5); c.clear();
	for (int i = 0; i < 2000; i++) { for (long k = r() % 1000000; k > 0; k--) tick(); t->h_adj = r() & 15; t->v_adj = r() & 15; t->shorter = r() % 3; }
	c.print("2000 changes of all three at random moments");
}
