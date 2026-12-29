// Every CRT Position value: the sync pulses are whole, once per line and picture, outside the
// picture, and the picture has the same number of lines. Then the values are changed while it runs.
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
int main()
{
	auto *t = new Vvideo_timing; t->ce_pix = 1; int bad = 0; const int F = 264 * 384;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	int fpmin = 999, bpmin = 999, hfmin = 999, hbmin = 999;
	for (int va = 0; va < 16; va++) for (int ha = 0; ha < 16; ha++) {
		t->h_adj = ha; t->v_adj = va; for (int i = 0; i < 2 * F; i++) tick();
		bool phs = t->hsync, pvs = t->vsync, phb = t->hblank, pvb = t->vblank; long n = 0, hr = -1, vr = -1, hb0 = -1, vb0 = -1, hf = -1, vf = -1; int hs = 0, vs = 0, e = 0;
		for (int i = 0; i < 4 * F; i++) {
			tick(); n++;
			if (t->hsync && !phs) { hs++; if (hr >= 0 && n - hr != 384) e |= 1; hr = n; if (hb0 >= 0) hfmin = std::min<long>(hfmin, n - hb0); }
			if (!t->hsync && phs) { if (hr >= 0 && n - hr != 30) e |= 2; hf = n; }
			if (t->vsync && !pvs) { vs++; if (vr >= 0 && n - vr != F) e |= 4; vr = n; if (n != hr) e |= 8; if (vb0 >= 0) fpmin = std::min<long>(fpmin, (n - vb0) / 384); }
			if (!t->vsync && pvs) { if (vr >= 0 && n - vr != 4 * 384) e |= 16; vf = n; }
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank && !t->hblank)) e |= 32;
			if (t->hblank && !phb) hb0 = n; if (!t->hblank && phb && hf >= 0) hbmin = std::min<long>(hbmin, n - hf);
			if (t->vblank && !pvb) vb0 = n; if (!t->vblank && pvb && vf >= 0) bpmin = std::min<long>(bpmin, (n - vf) / 384);
			phs = t->hsync; pvs = t->vsync; phb = t->hblank; pvb = t->vblank;
		}
		if (hs != 4 * 264 || vs != 4) e |= 64;
		if (e) { bad++; printf("H %d V %d: fault %d, %d line and %d picture pulses in 4 pictures\n", (ha ^ 8) - 8, (va ^ 8) - 8, e, hs, vs); }
	}
	printf("256 positions, %d with a fault; every one 264 lines of 384, line pulse 30 pixels, picture pulse 4 lines\n", bad);
	printf("least room: picture end to line pulse %d pixels, line pulse to picture %d, last line to picture pulse %d lines, picture pulse to first line %d\n", hfmin, hbmin, fpmin, bpmin);
	// changes while running: how long until the next pulse
	srand(1); long lh = 0, lv = 0, mh = 0, mv = 0, nh = 1 << 30, nv = 1 << 30, n = 0; bool phs = 0, pvs = 0;
	for (int k = 0; k < 3000; k++) {
		int w = 2 * F + rand() % F; int s = rand() % 3; for (int i = 0; i < w; i++) {
			tick(); n++; if (t->hsync && !phs) { if (lh) { mh = std::max(mh, n - lh); nh = std::min(nh, n - lh); } lh = n; }
			if (t->vsync && !pvs) { if (lv) { mv = std::max(mv, n - lv); nv = std::min(nv, n - lv); } lv = n; } phs = t->hsync; pvs = t->vsync; }
		if (s != 1) t->h_adj = t->h_adj + (rand() & 1 ? 1 : 15) & 15; if (s != 0) t->v_adj = t->v_adj + (rand() & 1 ? 1 : 15) & 15;
	}
	printf("3000 changes by one step while running: line pulses %ld to %ld pixels apart, picture pulses %.2f to %.2f lines apart\n", nh, mh, nv / 384.0, mv / 384.0);
	// any new value at any moment: every pulse must be whole
	long wh = 0, wv = 0, badh = 0, badv = 0, ph = 0, pv = 0, in = 0; lv = n; long far = 0, near = 1 << 30;
	for (int k = 0; k < 2000; k++) {
		t->h_adj = rand() & 15; t->v_adj = rand() & 15; int w = k & 1 ? rand() % (3 * F) + 1 : rand() % 400 + 1;
		for (int i = 0; i < w; i++) {
			tick(); n++;
			if (t->hsync) wh++; else if (phs) { ph++; if (wh != 30) badh++; wh = 0; }
			if (t->vsync) wv++; else if (pvs) { pv++; if (wv != 4 * 384) { badv++; } wv = 0; }
			if (t->vsync && !pvs) { if (pv > 1) { far = std::max(far, n - lv); near = std::min(near, n - lv); } lv = n; }
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank && !t->hblank)) in++;
			phs = t->hsync; pvs = t->vsync;
		}
	}
	printf("2000 random new positions at random moments: %ld line pulses, %ld not 30 pixels; %ld picture pulses, %ld not 4 lines; %ld pixels of the picture in a pulse; picture pulses %.1f to %.1f lines apart\n", ph, badh, pv, badv, in, near / 384.0, far / 384.0);
	return bad || badh || badv || in;
}
