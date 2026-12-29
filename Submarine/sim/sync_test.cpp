// Every H and V position: the sync must keep its length, its period and stay inside the blanking
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <set>
int main() {
	auto *t = new Vvideo_timing; t->mame = 0; t->ce_pix = 1; int bad = 0; long n = 0;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++; };
	for (int hv = 0; hv < 256; hv++) {
		t->h_adj = hv & 15; t->v_adj = hv >> 4;
		for (int i = 0; i < 384 * 264; i++) tick();
		std::set<long> hl, hp, vl, vp; long hs = -1, vs = -1; bool ph = t->hsync, pv = t->vsync, out = false;
		for (int i = 0; i < 384 * 264 * 3; i++) {
			tick();
			if (t->hsync && !ph) { if (hs >= 0) hp.insert(n - hs); hs = n; } if (!t->hsync && ph && hs >= 0) hl.insert(n - hs);
			if (t->vsync && !pv) { if (vs >= 0) vp.insert(n - vs); vs = n; } if (!t->vsync && pv && vs >= 0) vl.insert(n - vs);
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) out = true;
			ph = t->hsync; pv = t->vsync;
		}
		bool ok = !out && hl == std::set<long>{30} && hp == std::set<long>{384} && vl == std::set<long>{4*384} && vp == std::set<long>{384*264};
		if (!ok) { bad++; printf("bad: h %d v %d\n", hv & 15, hv >> 4); }
	}
	printf("256 settings, %d bad\n", bad);
}
