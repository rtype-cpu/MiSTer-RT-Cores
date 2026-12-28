// coin_pulse: random presses and pauses; every press must give one coin that the program sees for exactly four pictures
// verilator --cc --exe --build -Mdir obj_coin -o test_coin ../rtl/coin_pulse.sv test_coin.cpp
#include "Vcoin_pulse.h"
#include <cstdio>
#include <cstdlib>
int main() {
	Vcoin_pulse t; long clk = 0, coins = 0, presses = 0, bad = 0; int seen = 0; srand(1);
	const int P = 200;                                   // clocks per picture, 30 of them blank
	auto run = [&](int n) {
		while (n--) {
			int v = clk % P >= P - 30; bool rise = v && !t.vblank;
			t.vblank = v; t.clk = 0; t.eval(); t.clk = 1; t.eval(); clk++;
			if (rise && !t.pause) { if (t.coin) seen++; else if (seen) { coins++; bad += seen != 4; seen = 0; } }
		}
	};
	t.reset = 1; t.pause = t.button = t.vblank = 0; run(500); t.reset = 0;
	for (int i = 0; i < 20000; i++) {
		int hold = 1 + rand() % (i % 3 ? 10 * P : 150 * P / 10);
		t.button = 1; presses++; run(hold); t.button = 0; run(1 + rand() % 50);
		if (rand() % 4 == 0) { t.pause = 1; run(rand() % (5 * P)); t.button = 1; run(9); t.button = 0; run(9); t.pause = 0; }  // a press during a pause does not count
		run(7 * P);
	}
	run(20 * P); printf("%ld presses, %ld coins, %ld of a wrong length\n", presses, coins, bad); return presses != coins || bad;
}