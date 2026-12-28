// H/V Position: every value, then n random changes at random moments. Every sync pulse must stay whole.
#include "Vvideo_timing.h"
#include <cstdio>
#include <random>
int main() {
	Vvideo_timing t; long n = 0, hp = 0, vp = 0, badh = 0, badv = 0, vis = 0, hw = 0, vw = 0, hl = 0, vl = 0, hmin = 1e9, hmax = 0, vmin = 1e9, vmax = 0; bool h0 = 0, v0 = 0;
	std::mt19937 r(1);
	auto tick = [&](bool check) { t.ce_pix = (n & 7) == 7; t.clk = 0; t.eval(); t.clk = 1; t.eval(); n++;
		if (t.hsync) hw++; else if (h0) { if (check) { hp++; badh += hw != 28 * 8; } hw = 0; }
		if (t.vsync) vw++; else if (v0) { if (check) { vp++; badv += vw != 3 * 392 * 8; } vw = 0; }
		if (t.hsync && !h0) { if (hl && check) { long d = n - hl; if (d < hmin) hmin = d; if (d > hmax) hmax = d; } hl = n; }
		if (t.vsync && !v0) { if (vl && check) { long d = n - vl; if (d < vmin) vmin = d; if (d > vmax) vmax = d; } vl = n; }
		if (check) vis += (t.hsync && !t.hblank) || (t.vsync && !t.vblank);
		h0 = t.hsync; v0 = t.vsync; };
	const long F = 392 * 256 * 8;
	for (long k = 0; k < 2 * F; k++) tick(0);
	auto report = [&](const char *s) { printf("%s: %ld line pulses, %ld not whole; %ld picture pulses, %ld not whole; clocks with sync in the picture %ld; line distance %.1f to %.1f dots, picture distance %.2f to %.2f lines\n", s, hp, badh, vp, badv, vis, hmin / 8., hmax / 8., vmin / 3136., vmax / 3136.); hp = vp = 0; hmin = vmin = 1e9; hmax = vmax = 0; };
	for (int c = 0; c < 256; c++) { t.h_adj = c & 15; t.v_adj = c >> 4; for (long k = 0; k < 2 * F; k++) tick(1); }
	report("all 256 values");
	for (int c = 0; c < 1000; c++) { t.h_adj = r() & 15; t.v_adj = r() & 15; for (long k = r() % (F * 3 / 2); k >= 0; k--) tick(1); }
	report("1000 random changes");
	int near = 0; for (int c = 0; c < 1000; c++) { while (!(t.hsync || t.vsync)) tick(1); for (int k = r() % 300; k; k--) tick(1); t.h_adj = r() & 15; t.v_adj = r() & 15; for (long k = r() % F; k; k--) tick(1); near++; }
	report("1000 changes during or right after a sync pulse");
}
