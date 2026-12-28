// H, V Position and Shorter Picture. First every setting standing still, then changes at random moments: every sync must be whole and
// clear of the picture, every picture have its 384 x 224 dots with the right colour, taken just before ce_pix as the MiSTer does.
//   tb_hv [seed] [changes]     verilator --cc --exe --build --top-module hv_top hv_top.sv ../rtl/timing.sv ../rtl/shorter.sv tb_hv.cpp
#include "Vhv_top.h"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
typedef long long ll; typedef unsigned u32;
static u32 want(int x, int v) { u32 p = ((((x ^ v) & 31) << 10 | (x >> 4 & 31) << 5 | (v >> 3 & 31)) + ((v & 15) << 11)) & 0x7fff; u32 r = p >> 10, g = p >> 5 & 31, b = p & 31; return (r << 3 | r >> 2) << 16 | (g << 3 | g >> 2) << 8 | (b << 3 | b >> 2); }
int main(int argc, char **argv)
{
	auto *t = new Vhv_top; srand(argc > 1 ? atoi(argv[1]) : 1); int N = argc > 2 ? atoi(argv[2]) : 1000;
	ll clk = 0, hs = 0, vs = 0, hb0 = 0, hlast = 0; bool h0 = 0, v0 = 0, b0 = 1, w0 = 1; long hsn = 0, vsn = 0, bad = 0, inpic = 0, wrong = 0, moved = 0, pics = 0, badpic = 0, badlen = 0, in_h = 0, in_v = 0; int x = 0, line = 0, seen = 0; ll last = -1, gmin = 99, gmax = 0; bool settle = false; double front = 0, back = 0, len = 0; int width = 0;
	auto tick = [&]() {
		bool ce = t->ce_pix; if (ce) { if (last >= 0 && clk > 100) { gmin = std::min(gmin, clk - last); gmax = std::max(gmax, clk - last); } last = clk;
			if (!t->hblank && !t->vblank) { if (t->rgb != want(x, line + 16) && seen) wrong++; x++; } }
		u32 c = t->rgb; bool hb = t->hblank, vb = t->vblank, hsy = t->hsync, vsy = t->vsync;
		t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++;
		if (!ce && clk > 10 && (c != t->rgb || hb != t->hblank || vb != t->vblank || hsy != t->hsync || vsy != t->vsync)) moved++;
		if (t->hsync && !h0) { hs = clk; front = (clk - hb0) / 48.; if (settle && clk - hlast != 3150) badlen++; hlast = clk; } if (!t->hsync && h0) { hsn++; if (clk - hs != 228) bad++; }
		if (t->vsync && !v0) vs = clk; if (!t->vsync && v0) { vsn++; if (clk - vs != 9450) bad++; }
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) inpic++;
		if (!t->hblank && b0) back = (clk - hs) / 48.;
		if (t->hblank && !b0) { if (!t->vblank) { if (x != 384 && seen) badpic++; width = x; line++; } len = (clk - hs) / 48. - back; hb0 = clk; x = 0; }
		if (t->vblank && !w0) { if (seen) { pics++; if (line != 224) badpic++; } seen = 1; line = 0; }
		h0 = t->hsync; v0 = t->vsync; b0 = t->hblank; w0 = t->vblank;
	};
	const ll P = 3150 * 257;
	for (int m = 0; m < 3; m++) for (int k = 0; k < 256; k++) {
		t->shorter = m; t->h_adj = k & 15; t->v_adj = k >> 4; settle = false; for (ll i = 0; i < P + P / 2; i++) tick(); settle = true; ll q = vsn; for (ll i = 0; i < P; i++) tick(); if (vsn - q != 1) bad++; settle = false;
		if (k == 0) printf("Shorter Picture %d: picture %.2f to %.2f us after the start of the line sync, %.2f us long\n", m, back, back + len, len);
	}
	printf("768 settings: %ld line syncs, %ld picture syncs, %ld not whole, lines of another length %ld; pictures %ld, of the wrong size %ld, wrong dots %ld; ce_pix every %lld to %lld clocks\n", hsn, vsn, bad, badlen, pics, badpic, wrong, gmin, gmax);
	hsn = vsn = pics = 0; ll next = clk + 1000; int n = 0;
	while (n < N || clk < next) { if (clk == next) { in_h += t->hsync; in_v += t->vsync; t->h_adj = rand() & 15; t->v_adj = rand() >> 4 & 15; t->shorter = rand() % 4; n++; next = clk + (n == N ? 3000000 : rand() % 3 ? 1 + rand() % 1600000 : 1 + rand() % 20000); } tick(); }
	printf("%d changes, %ld in a line sync, %ld in a picture sync: %ld line syncs, %ld picture syncs, %ld not whole; pictures %ld, of the wrong size %ld, wrong dots %ld\n", n, in_h, in_v, hsn, vsn, bad, pics, badpic, wrong);
	printf("a sync inside the picture %ld clocks; signals moved without ce_pix %ld times\n", inpic, moved);
	return bad || inpic || wrong || badpic || moved || badlen;
}
