// The picture position is changed at random moments: is every sync whole and clear of the picture?
//   sync_change <changes>
#include "Vmouser_timing.h"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
int main(int argc, char **argv) {
	long want = argc > 1 ? atol(argv[1]) : 1000, changes = 0, clk = 0, next = 300000, bad = 0, hn = 0, vn = 0, over = 0;
	long hs = -1, vs = -1, hmin = 1 << 30, hmax = 0, vmin = 1 << 30, vmax = 0, wh = 0, wv = 0; bool ph = 0, pv = 0; srand(7);
	auto *t = new Vmouser_timing; t->ce_pix = 1; t->as_mame = 0; t->h_adj = t->v_adj = 0;
	while (changes < want || clk < next) {
		if (clk == next) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; if (++changes < want) next = clk + 1 + ((long)rand() * 32768 + rand()) % 250000; else next = clk + 400000; }
		t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++;
		bool h = t->hsync, v = t->vsync;
		if (h && !ph) { if (hs >= 0 && hn > 2) { hmin = std::min(hmin, clk - hs); hmax = std::max(hmax, clk - hs); } hs = clk; hn++; }
		if (!h && ph && hn > 1 && clk - hs != 32) { bad++; wh = clk - hs; }
		if (v && !pv) { if (vs >= 0) { vmin = std::min(vmin, clk - vs); vmax = std::max(vmax, clk - vs); } vs = clk; vn++; }
		if (!v && pv && vn > 1 && clk - vs != 8 * 384) { bad++; wv = clk - vs; }
		if ((h && !t->hblank) || (v && !t->vblank)) over++;
		ph = h; pv = v;
	}
	printf("changes %ld, pictures %ld, line syncs %ld, picture syncs %ld, not whole %ld (last %ld dots, %ld dots), over the picture %ld dots; line %ld to %ld dots, picture %.2f to %.2f lines\n", changes, vn, hn, vn, bad, wh, wv, over, hmin, hmax, vmin / 384., vmax / 384.);
	return bad || over;
}
