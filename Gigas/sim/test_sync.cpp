// Checks the syncs of rtl/video_timing.sv for every picture position, and while the position is changed.
#include "Vvideo_timing.h"
#include <cstdio>
#include <cstdlib>
int main()
{
	Vvideo_timing *t = new Vvideo_timing; long bad = 0, pictures = 0, moves = 0; t->ce_pix = 1;
	auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto picture = [&](bool strict, long change_at) {   // from one start of vsync to the next
		long n = 0, h_period = 0, h_len = 0, v_len = 0; bool ph, pv; long lines = 0; bool ok = true, first = true;
		do {
			ph = t->hsync; pv = t->vsync; if (n == change_at) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; moves++; }
			clk(); n++; h_period++;
			if (t->hsync) h_len++;
			if (t->vsync) v_len++;
			if (ph && !t->hsync) { ok &= h_len == 32 || first; h_len = 0; }
			if (!ph && t->hsync) { ok &= first || h_period == 384 || !strict; h_period = 0; lines++; first = false; }
			if (n > 384 * 600) { ok = false; break; }
		} while (!(!pv && t->vsync));
		ok &= v_len == 7 * 384 + (strict ? 0 : v_len - 7 * 384) && (!strict || (n == 384 * 263 && lines == 263));
		ok &= v_len >= 7 * 384 - 32 && v_len <= 7 * 384 + 32;
		pictures++; if (!ok) { bad++; if (bad < 9) printf("FAIL h %d v %d: %ld pixels, %ld lines, vsync %ld\n", t->h_adj, t->v_adj, n, lines, v_len); }
	};
	for (int i = 0; i < 384 * 600; i++) clk();
	for (int a = 0; a < 256; a++) { t->h_adj = a & 15; t->v_adj = a >> 4; for (int i = 0; i < 384 * 600; i++) clk(); while (!t->vsync) clk(); while (t->vsync) clk(); while (!t->vsync) clk(); picture(true, -1); }
	for (int i = 0; i < 300; i++) picture(false, rand() % (384 * 263));
	printf("sync: %ld of %ld pictures right, %ld position changes\n", pictures - bad, pictures, moves); return bad != 0;
}
