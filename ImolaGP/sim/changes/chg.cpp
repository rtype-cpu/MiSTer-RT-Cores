// frame.sv alone: settings changed at any moment, as the menu does. Every sync pulse has to stay whole, and the
// outputs must not move in the clock where ce is taken. chg [changes] [kinds: 1 position only, 2 also panel and flip]
#include "Vframe.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main(int c, char **v) {
	long want = c > 1 ? atol(v[1]) : 1000; int kinds = c > 2 ? atoi(v[2]) : 1; srand(4711);
	auto *t = new Vframe; t->run = 1; t->panel_in = 1; int x = 0, line = 0; long clk = 0, hr = 0, vr = 0, hn = 0, vn = 0, frames = 0, changes = 0, in_h = 0, in_v = 0;
	long wh = 0, wv = 0, inpic = 0, count = 0, moved = 0, ces = 0, vwid = 0; bool ph = false, pv = false; long next = 3000000; int hmin = 1 << 30, hmax = 0; long pmin = 1 << 30, pmax = 0;
	bool was_ce = false; unsigned long long was = 0;
	auto out = [&]() { return (unsigned long long)t->rgb | (unsigned long long)t->hblank << 24 | t->vblank << 25 | t->hsync << 26 | t->vsync << 27; };
	while (changes < want || clk < next) {
		if (clk == next && changes < want) { t->h_in = rand() & 15; t->v_in = rand() & 15; if (kinds > 1) { int r = rand(); t->panel_in = r >> 4 & 1; t->flip_in = r >> 5 & 1; }
			changes++; in_h += t->hsync; in_v += t->vsync; bool aim = changes % 4 == 0;
			next = clk + 1000 + (rand() * 32768L + rand()) % (aim ? 3072 * 20 : 786432 * 2); if (changes == want) next = clk + 786432 * 3; }
		t->line_start = x == 0; t->line = line; t->pix_ce = x % 12 == 5; t->pix_on = 1; t->pix_x = x / 12; t->pix_y = line - 16; t->pix = rand() >> 3 & 15; for (int i = 0; i < 4; i++) t->digits[i] = 0x81234567;
		t->clk = 1; t->eval(); t->clk = 0; t->eval(); clk++;
		if (was_ce) { ces++; if (out() != was) moved++; } was_ce = t->ce; was = out();
		if (++x == 3072) { x = 0; line = (line + 1) & 255; if (!line) { frames++; if (frames > 2) { if (hn != 256) count++; if (vn != 1) count++; } hn = vn = 0; } }
		if (t->hsync && !ph) { if (frames > 2) { long p = clk - hr; if (p < pmin) pmin = p; if (p > pmax) pmax = p; } hr = clk; hn++; }
		if (!t->hsync && ph) { int w = clk - hr; if (frames > 2 && w != 25 * 9 && w != 19 * 12) wh++; if (kinds == 1 && frames > 2 && w != 225) wh++; if (frames > 2) { if (w < hmin) hmin = w; if (w > hmax) hmax = w; } }
		if (t->vsync && !pv) { vr = clk; vn++; if (!t->hsync || ph) wv++; } if (!t->vsync && pv) { vwid = clk - vr; if (frames > 2 && vwid != 3 * 3072) wv++; }
		if (frames > 2 && ((t->hsync && !t->hblank) || (t->vsync && !t->vblank))) inpic++;
		ph = t->hsync; pv = t->vsync; }
	printf("%ld changes (%ld during hsync, %ld during vsync) in %ld pictures: wrong hsync %ld (%.2f-%.2f us), wrong vsync %ld, pictures with a wrong number %ld, sync in the picture %ld, hsync distance %ld-%ld clocks\n", changes, in_h, in_v, frames, wh, hmin / 48., hmax / 48., wv, count, inpic, pmin, pmax);
	printf("outputs moved in the clock of ce: %ld of %ld\n", moved, ces); }
