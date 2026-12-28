// Random writes to rtl/sn76489.sv and to a plain model of the SN76489A.
// Before the first write to the noise register the model uses rate 0, MAME a period of 0.
#include "Vsn76489.h"
#include <cstdio>
#include <random>
int main()
{
	auto *t = new Vsn76489; std::mt19937 g(1); long bad = 0, n = 0;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	int vt[16]; double o = 32767 / 4; for (int i = 0; i < 15; i++) { vt[i] = o; o /= 1.258925412; } vt[15] = 0;
	int reg[8] = {0}, last = 0, period[4] = {1024, 1024, 1024, 32}, count[4] = {0}, out[4] = {0}, vol[4] = {0}, rng = 0x10000;
	t->reset = 1; t->ce = 0; t->we = 0; tick(); tick(); t->reset = 0;
	for (int s = 0; s < 4000000; s++) {
		for (int c = 0; c < 16; c++) { t->ce = 1; tick(); } t->ce = 0;
		for (int i = 0; i < 3; i++) if (--count[i] <= 0) { out[i] ^= 1; count[i] = period[i]; }
		if (--count[3] <= 0) { bool a = rng & 4, b = (rng & 8) && (reg[6] & 4); rng = rng >> 1 | (a != b ? 0x10000 : 0); count[3] = period[3]; }
		out[3] = rng & 1;
		if (g() % 400 == 0) {
			int d = g() & 255; if (g() % 3 == 0) d = (d & 0x7f) | (g() & 1) << 7; if ((d & 0x80) && g() % 2) d &= 0xef;
			t->we = 1; t->din = d; tick(); t->we = 0;
			int r = d & 0x80 ? (last = d >> 4 & 7) : last; if (d & 0x80) reg[r] = (reg[r] & 0x3f0) | (d & 15);
			if (r == 0 || r == 2 || r == 4) { if (!(d & 0x80)) reg[r] = (reg[r] & 15) | (d & 63) << 4; period[r / 2] = reg[r] ? reg[r] : 1024; if (r == 4 && (reg[6] & 3) == 3) period[3] = period[2] * 2; }
			else if (r & 1) { vol[r / 2] = vt[d & 15]; if (!(d & 0x80)) reg[r] = (reg[r] & 0x3f0) | (d & 15); }
			else { if (!(d & 0x80)) reg[6] = d & 15; period[3] = (reg[6] & 3) == 3 ? period[2] * 2 : 32 << (reg[6] & 3); rng = 0x10000; out[3] = 0; }
		}
		tick(); tick(); tick();
		int want = 0; for (int i = 0; i < 4; i++) if (out[i]) want += vol[i];
		n++; if (t->dout != want && bad++ < 5) printf("step %d: %d instead of %d\n", s, t->dout, want);
	}
	printf("sn76489: %ld of %ld steps right\n", n - bad, n); return bad != 0;
}
