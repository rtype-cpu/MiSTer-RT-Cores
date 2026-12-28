// board rom.bin resets seed sexy   the whole board with its program in the model of the SDRAM, refresh at random moments and resets at
// random moments, half of them while a word is on its way. After each reset the first 2000 instructions must be those after the first start
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <random>
#include <vector>
#define T(x) r->top__DOT__##x
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	std::vector<unsigned char> rom(1 << 21, 0); FILE *f = fopen(argv[1], "rb"); if (!f) return 2; fread(rom.data(), 1, rom.size(), f); fclose(f);
	int resets = atoi(argv[2]); std::mt19937 rng(atoi(argv[3])); auto rnd = [&](int a, int b) { return a + (int)(rng() % (b - a + 1)); };
	auto *t = new Vtop; auto *r = t->rootp; long moved = 0; bool shake = false, free_ = true;
	auto tick = [&]() { auto &rt = T(store__DOT__sdram__DOT__rtimer); if (rt < 100) free_ = true; if (shake && free_ && rt >= 100 && rng() % 40 == 0) { rt = 299; free_ = false; moved++; } bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	auto put = [&]() { t->set = 0; t->eval(); t->set = 1; t->eval(); };
	for (size_t i = 0; i < rom.size(); i++) T(rom)[i] = rom[i];
	t->sexy = atoi(argv[4]); t->in_p1 = t->in_p2 = 0xff; t->in_dsw = 0xbf; t->reset = 1; put(); while (!t->rom_ready) tick(); shake = true;
	unsigned long long first = 0; int bad = 0, inflight = 0; double secs = 0;
	for (int k = 0; k <= resets; k++) {
		for (int i = k & 1 ? rnd(1, 40) : rnd(41, 3000); i--;) tick();                 // the reset lasts so long
		t->reset = 0; put();
		// addresses and bytes of the instructions
		unsigned long long sum = 1469598103934665603ULL; int n = 0; bool old = false; unsigned a = 0, d = 0; auto see = [&]() { bool now = !B(m1_n) && !B(rd_n) && !B(mreq_n); if (now) { a = B(ma); d = B(mdi); } else if (old && n < 2000) { sum = (sum ^ (a << 8 | d)) * 1099511628211ULL; if (!n && a) bad++; n++; } old = now; };
		long len = k % 6 == 5 ? rnd(20000000, 60000000) : rnd(400000, 4000000); secs += len / 42954544.;
		for (long i = 0; i < len; i++) { tick(); see(); }
		if (!k) first = sum; else if (sum != first) { bad++; printf("reset %d: other start\n", k); }
		if (k & 1) while (!T(store__DOT__r)) tick(); inflight += T(store__DOT__r);
		t->reset = 1; put();
	}
	printf("resets %d, %d of them with a word on its way, other starts %d; %.1f s; reads %d, wrong %d, longest %d clocks, there at least %d clocks before the end; refresh moved %ld times\n",
		resets, inflight, bad, secs, (int)T(reads), (int)T(wrong), (int)T(longest), (int)T(margin), moved);
	return 0;
}
