// Random writes to the sound chip against a model of the behaviour in MAME's sn76496.cpp
// (SN76489: 15 bit noise register, bits 0 and 1 mixed). Compares every output sample.
// SPDX-License-Identifier: GPL-3.0-or-later
#include "Vsn76489.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <random>

struct Model {
	int reg[8] = {}, period[4] = {0x400, 0x400, 0x400, 32}, count[4] = {}, out[4] = {}, last = 0, rng = 0x4000, div = 15;
	int vol[4] = {15, 15, 15, 15};
	void write(int d)
	{
		int r = d & 0x80 ? last = d >> 4 & 7 : last;
		if (d & 0x80) reg[r] = (reg[r] & 0x3f0) | (d & 15);
		if (r == 6) {
			if (!(d & 0x80)) reg[6] = d & 15;
			int n = reg[6] & 3; period[3] = n == 3 ? period[2] << 1 : 32 << n; rng = 0x4000; out[3] = 0;
		}
		else if (r & 1) { vol[r >> 1] = d & 15; }
		else {
			if (!(d & 0x80)) reg[r] = (reg[r] & 15) | (d & 63) << 4;
			period[r >> 1] = reg[r] ? reg[r] : 0x400;
			if (r == 4 && (reg[6] & 3) == 3) period[3] = period[2] << 1;
		}
	}
	void step()                 // one chip clock
	{
		if (div--) return;
		div = 15;
		for (int i = 0; i < 3; i++) if (--count[i] <= 0) { out[i] ^= 1; count[i] = period[i]; }
		if (--count[3] <= 0) {
			int fb = (rng & 1) != ((rng & 2) && (reg[6] & 4)); rng = rng >> 1 | (fb ? 0x4000 : 0);
			out[3] = rng & 1; count[3] = period[3];
		}
	}
	int level() const
	{
		static const int t[16] = {8191, 6506, 5168, 4105, 3260, 2590, 2057, 1634, 1298, 1031, 819, 650, 516, 410, 326, 0};
		int s = 0; for (int i = 0; i < 4; i++) if (out[i]) s += t[vol[i]];
		return s;
	}
};

int main(int argc, char **argv)
{
	long steps = argc > 1 ? atol(argv[1]) : 3000000, bad = 0, writes = 0, loud = 0;
	Vsn76489 *t = new Vsn76489; Model m; std::mt19937 g(1);
	auto tick = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->ce = t->we = 0; tick(); tick(); t->reset = 0;
	for (long i = 0; i < steps; i++) {
		t->ce = 1; tick(); t->ce = 0; m.step();
		if (g() % 400 == 0) {
			int d = g() & 255; if (g() % 3 == 0) d = 0x80 | (g() % 3) << 5 | (d & 15);
			t->we = 1; t->din = d; tick(); t->we = 0; m.write(d); writes++;
			if (g() % 4 == 0) { d = g() % 3; t->we = 1; t->din = d; tick(); t->we = 0; m.write(d); writes++; }
		}
		tick(); tick();
		if (t->dout != m.level() && bad++ < 5) printf("  clock %ld: %d, not %d\n", i, (int)t->dout, m.level());
		loud += t->dout != 0;
	}
	printf("sn76489: %ld clocks, %ld writes, %ld samples not silent, %ld wrong\n", steps, writes, loud, bad);
	return bad != 0;
}
