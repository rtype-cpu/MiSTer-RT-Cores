// Checks the controls module against the port bits of MAME's equites.cpp.
#include "Vcontrols.h"
#include <cstdio>
int bad = 0; void ck(const char *w, int got, int want) { if (got != want) { bad++; printf("%s: %04X, expected %04X\n", w, got, want); } }
int main() {
	auto *t = new Vcontrols; auto c = [&](int n = 1) { while (n--) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); } };
	t->reset = 1; t->test_mode = 0; t->frame = 0; t->kind = 0; t->joy1 = t->joy2 = t->dip = 0; c(3); t->reset = 0; c(3);
	// joystick bit -> port bit: right left down up b1 b2 b3 start
	int m[8] = {2, 3, 1, 0, 4, 5, 6, 7};
	for (int i = 0; i < 8; i++) { t->joy1 = 1 << i; c(2); ck("player 1", t->in0, 1 << m[i]); t->joy1 = 0; t->joy2 = 1 << i; c(2); ck("player 2", t->in0, 256 << m[i]); t->joy2 = 0; }
	t->joy1 = 1 << 8; c(2); ck("start 2", t->in0, 0x8000); t->joy1 = 1 << 9; c(2); ck("coin 1", t->in1, 1); t->joy1 = 0; t->joy2 = 1 << 9; c(2); ck("coin 2", t->in1, 2); t->joy2 = 0;
	t->kind = 2; t->joy1 = 1 << 10; c(2); ck("service", t->in1, 4); t->joy1 = 0;
	int e[2][6] = {{4, 8, 16, 32, 64, 128}, {4, 8, 32, 64, 16, 128}};
	for (int k = 0; k < 2; k++) for (int i = 0; i < 6; i++) { t->kind = k; t->dip = 1 << i; c(2); ck("switch", t->in1, e[k][i]); }
	t->dip = 0; t->joy1 = 1 << 11; c(2); ck("pause on", t->paused, 1); t->joy1 = 0; c(2); t->joy1 = 1 << 11; c(2); ck("pause off", t->paused, 0); t->joy1 = 0;
	t->test_mode = 1; t->reset = 1; c(3); t->reset = 0; c(2); ck("test coins", t->in1, 3); for (int i = 0; i < 200; i++) { t->frame = 1; c(); t->frame = 0; c(); } ck("test ends", t->in1, 0);
	printf(bad ? "%d errors\n" : "controls: all right\n", bad); return bad != 0;
}
