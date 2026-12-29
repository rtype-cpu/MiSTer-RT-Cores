// Coin presses of 0.02 to 2 s at random moments: tb rom seed presses play pad
#include "Vtop_coin.h"
#include "Vtop_coin___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int argc, char **argv)
{
	std::vector<unsigned char> rom(0xC000); FILE *f = fopen(argv[1], "rb"); if (fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2;
	unsigned long rs = atol(argv[2]); const int N = atoi(argv[3]); const bool play = atoi(argv[4]);
	auto rnd = [&]() { rs = rs * 6364136223846793005UL + 1442695040888963407UL; return (long)(rs >> 33); };
	auto *t = new Vtop_coin; auto *r = t->rootp; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->joy_0 = t->joy_1 = 0; const bool pad = atoi(argv[5]); auto btn = [&](int b, bool on) { auto &j = pad ? t->joy_1 : t->joy_0; j = on ? j | 1 << b : j & ~(1 << b); }; t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; for (int i = 0; i < 100; i++) tick(); t->reset = 0;
	const double len[] = {0.02, 0.03, 0.05, 0.1, 0.5, 1, 2}; int ok[7] = {}, all[7] = {};
	// SIM_FAST: 12 million clocks are one second
	const double S = 12e6; long cnt = 0; int games = 0;
	auto run = [&](long n) { while (n--) { tick(); if (t->dbg_we && t->dbg_a == 0x6005 && t->dbg_do == 2) cnt++; } };
	run(S * 4);
	for (int k = 0; k < N; k++) {
		int q = k % 7; long c0 = cnt; int m0 = r->top_coin__DOT__board__DOT__wram__DOT__mem[0xa];
		btn(9, true); run(S * len[q]); btn(9, false); run(S * 0.02 + rnd() % (long)(S / 2));
		int m1 = r->top_coin__DOT__board__DOT__wram__DOT__mem[0xa]; all[q]++; bool good = cnt - c0 == 1; ok[q] += good;
		if (!good) printf("press %d of %.2f s: %ld counts, credits %02x to %02x\n", k, len[q], cnt - c0, m0, m1);
		if (play && k % 14 == 3) { btn(7, true); run(S / 5); btn(7, false); games++; }
	}
	for (int q = 0; q < 7; q++) printf("%.2f s: %d of %d count once\n", len[q], ok[q], all[q]);
	printf("coin sounds %ld, credits now %02x, start pressed %d times\n", cnt, r->top_coin__DOT__board__DOT__wram__DOT__mem[0xa], games);
}
