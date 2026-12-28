// Every CRT Position value: the sync pulses are whole, once per line and picture, outside the
// picture, and the picture has the same number of lines. Then the values are changed while it runs.
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
int main()
{
	auto *t = new Vvideo_timing; t->ce_pix = 1; int bad = 0; const int F = 256 * 256;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	int fpmin = 999, bpmin = 999, hfmin = 999, hbmin = 999;
	for (int va = 0; va < 16; va++) for (int ha = 0; ha < 16; ha++) {
		t->h_adj = ha; t->v_adj = va; for (int i = 0; i < 2 * F; i++) tick();
		bool phs = t->hsync, pvs = t->vsync, phb = t->hblank, pvb = t->vblank; long n = 0, hr = -1, vr = -1, hb0 = -1, vb0 = -1, hf = -1, vf = -1; int hs = 0, vs = 0, e = 0;
		for (int i = 0; i < 4 * F; i++) {
			tick(); n++;
			if (t->hsync && !phs) { hs++; if (hr >= 0 && n - hr != 256) e |= 1; hr = n; if (hb0 >= 0) hfmin = std::min<long>(hfmin, n - hb0); }
			if (!t->hsync && phs) { if (hr >= 0 && n - hr != 19) e |= 2; hf = n; }
			if (t->vsync && !pvs) { vs++; if (vr >= 0 && n - vr != F) e |= 4; vr = n; if (n != hr) e |= 8; if (vb0 >= 0) fpmin = std::min<long>(fpmin, (n - vb0) / 256); }
			if (!t->vsync && pvs) { if (vr >= 0 && n - vr != 3 * 256) e |= 16; vf = n; }
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank && !t->hblank)) e |= 32;
			if (t->hblank && !phb) hb0 = n; if (!t->hblank && phb && hf >= 0) hbmin = std::min<long>(hbmin, n - hf);
			if (t->vblank && !pvb) vb0 = n; if (!t->vblank && pvb && vf >= 0) bpmin = std::min<long>(bpmin, (n - vf) / 256);
			phs = t->hsync; pvs = t->vsync; phb = t->hblank; pvb = t->vblank;
		}
		if (hs != 4 * 256 || vs != 4) e |= 64;
		if (e) { bad++; printf("H %d V %d: fault %d, %d line and %d picture pulses in 4 pictures\n", (ha ^ 8) - 8, (va ^ 8) - 8, e, hs, vs); }
	}
	printf("256 positions, %d with a fault; every one 256 lines of 256, line pulse 19 pixels, picture pulse 3 lines\n", bad);
	printf("least room: picture end to line pulse %d pixels, line pulse to picture %d, last line to picture pulse %d lines, picture pulse to first line %d\n", hfmin, hbmin, fpmin, bpmin);
	// changes while running: how long until the next pulse
	srand(1); long lh = 0, lv = 0, mh = 0, mv = 0, nh = 1 << 30, nv = 1 << 30, n = 0; bool phs = 0, pvs = 0;
	for (int k = 0; k < 3000; k++) {
		int w = 2 * F + rand() % F; int s = rand() % 3; for (int i = 0; i < w; i++) {
			tick(); n++; if (t->hsync && !phs) { if (lh) { mh = std::max(mh, n - lh); nh = std::min(nh, n - lh); } lh = n; }
			if (t->vsync && !pvs) { if (lv) { mv = std::max(mv, n - lv); nv = std::min(nv, n - lv); } lv = n; } phs = t->hsync; pvs = t->vsync; }
		if (s != 1) t->h_adj = t->h_adj + (rand() & 1 ? 1 : 15) & 15; if (s != 0) t->v_adj = t->v_adj + (rand() & 1 ? 1 : 15) & 15;
	}
	printf("3000 changes by one step while running: line pulses %ld to %ld pixels apart, picture pulses %.2f to %.2f lines apart\n", nh, mh, nv / 256.0, mv / 256.0);
	return bad != 0;
}
