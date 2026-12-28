// Checks josvolly_timing.sv: 1000 random changes of the H and V Position at random moments, every sync pulse has to stay whole
#include "Vjosvolly_timing.h"
#include <cstdio>
#include <cstdlib>
#include <map>
int main()
{
	auto *t = new Vjosvolly_timing; srand(5); std::map<long, long> hw, vw, hp, vp; long now = 0, hr = -1, vr = -1; bool h = 0, v = 0; long changes = 0, next = 400000, insync = 0;
	t->as_mame = 0; t->h_adj = t->v_adj = 0;
	while (changes < 1000 || now < next + 400000) {
		if (now >= next && changes < 1000) {          // every third change is put into a sync on purpose
			if (changes % 3 || t->hsync || t->vsync) { insync += t->hsync || t->vsync; t->h_adj = rand() & 15; t->v_adj = rand() & 15; changes++; next = now + rand() % 1200000; }
		}
		t->ce_pix = now % 6 == 0; t->clk = 0; t->eval(); t->clk = 1; t->eval(); now++;
		if (now < 300000) { h = t->hsync; v = t->vsync; continue; }
		if (t->hsync != h) { if (!h) { if (hr >= 0) hp[now - hr]++; hr = now; } else if (hr >= 0) hw[now - hr]++; h = !h; }
		if (t->vsync != v) { if (!v) { if (vr >= 0) vp[now - vr]++; vr = now; } else if (vr >= 0) vw[now - vr]++; v = !v; }
	}
	auto range = [](const char *n, std::map<long, long> &m, double k, const char *u) { long c = 0; for (auto &x : m) c += x.second; printf("%s: %ld, %.3f to %.3f %s\n", n, c, m.begin()->first / k, m.rbegin()->first / k, u); };
	printf("%ld changes, %ld of them during a sync, %.1f s\n", changes, insync, now / 36e6);
	range("line sync pulses, width", hw, 36, "us"); range("from one to the next", hp, 36, "us"); range("picture sync pulses, width", vw, 2304, "lines"); range("from one to the next", vp, 2304, "lines");
	return 0;
}
