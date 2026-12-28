// tb rom.bin [seed]     every byte of the program through the store, in order and in random order; the refresh comes at random
// moments at least 100 clocks apart (the core: always 300), some reads are broken off as by a reset and another address follows. Read as the processor does at the shortest:
// the byte must be there 17 clocks after the start, at least 12 clocks between two reads
#include "Vrt.h"
#include "Vrt___024root.h"
#include <cstdio>
#include <cstdlib>
#include <random>
#include <vector>
int main(int argc, char **argv)
{
	std::vector<unsigned char> rom(1 << 21, 0); FILE *f = fopen(argv[1], "rb"); if (!f) return 2; size_t len = fread(rom.data(), 1, rom.size(), f); fclose(f);
	std::mt19937 rng(argc > 2 ? atoi(argv[2]) : 1); auto rnd = [&](int a, int b) { return a + (int)(rng() % (b - a + 1)); };
	auto *t = new Vrt; auto &rt = t->rootp->rt__DOT__store__DOT__sdram__DOT__rtimer; auto &busy = t->rootp->rt__DOT__store__DOT__r;
	long moved = 0; bool shake = false, free_ = true; auto tick = [&]() { if (rt < 100) free_ = true; if (shake && free_ && rt >= 100 && rng() % 40 == 0) { rt = 299; free_ = false; moved++; } t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	while (!t->ready) tick();
	// loaded twice, the first time with other bytes; before the second a read is under way
	for (int k = 0; k < 2; k++) {
		if (k) { t->rd = 1; t->a = 0; for (int i = rnd(1, 6); i--;) tick(); shake = true; }
		for (size_t i = 0; i < rom.size(); i++) { t->wa = i; t->wd = k ? rom[i] : rom[i] ^ 0x5a; t->wr = 1; tick(); t->wr = 0; t->rd = 0; t->eval(); while (t->wr_wait) tick(); if (rng() % 8 == 0) tick(); }
	}
	long n = 0, wrong = 0, late = 0, cut = 0, inflight = 0; int longest = 0;
	for (int k = 0; k < 2; k++) for (size_t i = 0; i < len; i++) {
		if (rng() % 16 == 0) { t->a = rng() % len; t->rd = 1; for (int j = rnd(1, 12); j--;) tick(); cut++; inflight += busy; t->rd = 0; t->a = rng() % 4 ? rng() % len : 0; for (int j = rnd(12, 20); j--;) tick(); }
		size_t a = k ? rng() % len : i; t->a = a; t->rd = 1; int there = 0;
		for (int j = 1; j <= 17; j++) { tick(); if (!t->late) { if (!there) there = j; if (t->q != rom[a]) { wrong++; break; } } else there = 0; }
		if (!there) late++; else if (there > longest) longest = there;
		n++; t->rd = 0; for (int j = rnd(12, 30); j--;) tick();
	}
	printf("bytes %zu; compared %ld (all in order, as many at random), wrong %ld, late %ld, longest %d of 17 clocks; reads broken off %ld, %ld of them with the memory still busy; refresh moved %ld times\n", len, n, wrong, late, longest, cut, inflight, moved);
	return wrong || late;
}
