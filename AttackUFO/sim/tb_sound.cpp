// Sound part of the video chip: length of one wave in processor cycles for every value of every voice,
// against the formula of MAME (mos6560.cpp): cycles = 256, 128, 64 or 32 * (128 - ((value + 1) & 127))
#include "Vvic6560.h"
#include "Vvic6560___024root.h"
#include <cstdio>
int main()
{
	auto *t = new Vvic6560; auto *r = t->rootp; long bad = 0, n = 0, silent = 0; const int mul[4] = {256, 128, 64, 32};
	auto cyc = [&]() { t->ce_cpu = 1; t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto wr = [&](int a, int d) { t->cs = 1; t->we = 1; t->a = a; t->din = d; cyc(); t->cs = 0; t->we = 0; };
	t->ce_pix = 0; t->reset = 1; cyc(); t->reset = 0; wr(14, 15);
	for (int v = 0; v < 4; v++) for (int x = 128; x < 256; x++) {
		for (int k = 0; k < 4; k++) wr(10 + k, k == v ? x : 0);
		long want = mul[v] * (128 - ((x + 1) & 127)), c = 0, last = -1, len = 0, high = 0; int up = 0; bool p = r->vic6560__DOT__sr[v] & 1;
		while (up < 4) { cyc(); c++; bool q = r->vic6560__DOT__sr[v] & 1; if (q && !p) { up++; if (up == 3) last = c; if (up == 4) len = c - last; } if (up == 3) high += q; p = q; }
		n++; if (len != want || high * 2 != want) { bad++; printf("voice %d value %02x: %ld cycles, %ld high, want %ld\n", v, x, len, high, want); }
	}
	for (int v = 0; v < 4; v++) { for (int k = 0; k < 4; k++) wr(10 + k, k == v ? 0x7e : 0); for (int k = 0; k < 40000; k++) cyc(); int s = t->sound; bool ch = false; for (int k = 0; k < 40000; k++) { cyc(); ch |= t->sound != s; } if (ch || s) printf("voice %d off: not silent (%d)\n", v, s); else silent++; }
	wr(13, 0xfe); int lo = 0, mx = 0; long chg = 0; int o = t->sound; for (int k = 0; k < 2000000; k++) { cyc(); int s = t->sound; if (s != o) chg++; o = s; if (s > mx) mx = s; if (!s) lo++; }
	printf("values tried %ld, wrong %ld; voices silent with bit 7 off %ld of 4\nnoise at value fe: %ld changes in 2000000 cycles, low %.1f %% of the time, highest output %d\n", n, bad, silent, chg, lo / 20000.0, mx);
	return bad != 0;
}
