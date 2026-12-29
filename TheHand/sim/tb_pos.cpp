// CRT position and picture length. Everything is measured in 48 MHz clocks.
//   tb all S        every H and V position with picture length S, Flip Screen off and on, two pictures each
//   tb move seed N  N changes of position and length at random moments
#include "Vthehand_board.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <set>
static const long DOT = 8, LINE = 384 * DOT, PIC = LINE * 264;
int main(int argc, char **argv)
{
	auto *t = new Vthehand_board; t->p1 = t->p2 = 0xff; t->dsw = 0xad;
	const bool move = argv[1][0] == 'm';
	unsigned long rs = move ? atol(argv[2]) : 1; const long N = move ? atol(argv[3]) : 512; const int S = move ? 0 : atoi(argv[2]);
	auto rnd = [&]() { rs = rs * 6364136223846793005UL + 1442695040888963407UL; return (long)(rs >> 33); };
	long clk = 0, n = 0, bad = 0, hs = -1, vs = -1, hb = -1, nh = 0, nv = 0, np = 0, inh = 0, inv = 0, inp = 0, vb = -1, ce_old = 0, cmin = 99, cmax = 0;
	long lmin = 1 << 30, lmax = 0, fmin = 1 << 30, fmax = 0; int x = 0, y = 0; bool phs = false, pvs = false, phb = true, pvb = true; std::set<long> hpos, vpos, lens;
	auto fault = [&](const char *s, long v) { bad++; if (bad < 20) printf("%s %ld, change %ld\n", s, v, n); };
	auto set = [&]() {
		if (move) { t->h_adj = rnd() & 15; t->v_adj = rnd() & 15; t->shorter = rnd() & 3; }
		else { t->h_adj = n & 15; t->v_adj = n >> 4 & 15; t->osd_flip = n >> 8; t->shorter = S; }
	};
	long next = 3 * PIC;
	while (n < N || clk < next) {
		if (clk == next) { set(); inh += t->hsync; inv += t->vsync; inp += !t->hblank && !t->vblank; n++; next += move ? PIC / 3 + rnd() % (2 * PIC) : 3 * PIC; }
		// outputs as they are before the clock edge that ends ce_pix
		const bool ce = t->ce_pix, h = t->hsync, v = t->vsync, b = t->hblank, w = t->vblank;
		t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++;
		if (!ce) continue;
		if (ce_old && n) { long g = clk - ce_old; if (g < cmin) cmin = g; if (g > cmax) cmax = g; if (g < 7) fault("ce_pix after", g); } ce_old = clk;
		if (n) {
			if (h && !phs) { long p = clk - hs; if (p < lmin) lmin = p; if (p > lmax) lmax = p; if (p % DOT || p < LINE - 15 * DOT || p > LINE + 15 * DOT || false) fault("line", p); nh++; hpos.insert((clk - hb) / DOT); }
			if (!h && phs && clk - hs != 32 * DOT) fault("line pulse", clk - hs);
			if (v && !pvs) { long p = clk - vs; if (p < fmin) fmin = p; if (p > fmax) fmax = p; if (p % LINE || p < LINE * 248 || p > LINE * 280) fault("picture", p); nv++; vpos.insert((clk - vb) / LINE); }
			if (!v && pvs && clk - vs != 8 * LINE) fault("picture pulse", clk - vs);
			if (h && !b) fault("line pulse in the picture", 0);
			if (v && !w) fault("picture pulse in the picture", 0);
			if (b && !phb && !w) { y++; if (x != 288) fault("dots", x); }
			if (w && !pvb) { np++; if (y != 224) fault("lines", y); }
		}
		if (!b && phb && !w) hb = -clk;
		if (b && !phb && !w) { if (n) lens.insert(clk + hb); }
		if (b && !phb) hb = clk;
		if (w && !pvb) { vb = clk; y = 0; }
		if (h && !phs) hs = clk;
		if (v && !pvs) vs = clk;
		if (!b && !w) x++; else x = 0;
		phs = h; pvs = v; phb = b; pvb = w;
	}
	printf("%ld settings; changed during line pulse %ld, picture pulse %ld, visible part %ld; %ld line pulses, %ld picture pulses, %ld pictures, faults %ld\n", n, inh, inv, inp, nh, nv, np, bad);
	printf("lines %.2f..%.2f dots, pictures %.2f..%.2f lines, ce_pix every %ld..%ld clocks, line pulse %ld..%ld dots after the blank starts (%zu), picture pulse %ld..%ld lines (%zu), 288 dots last", lmin / 8.0, lmax / 8.0, fmin / (double)LINE, fmax / (double)LINE, cmin, cmax, *hpos.begin(), *hpos.rbegin(), hpos.size(), *vpos.begin(), *vpos.rbegin(), vpos.size());
	for (long q : lens) printf(" %ld", q); puts(" clocks");
}
