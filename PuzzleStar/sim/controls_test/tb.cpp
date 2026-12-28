// Coin presses of 0.1, 0.5 and 2 s and all other buttons through controls.sv
#include "Vcontrols.h"
#include <cstdio>
int main() {
	auto *t = new Vcontrols; long n = 0, falls = 0, low = 0, len = 0, bad = 0; bool old = true; const long S = 42954544;
	t->dsw = 0x3f; t->spare = 0x3f;
	auto run = [&](long k) { while (k--) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++; bool c = t->in_dsw >> 7; if (!c && old) { falls++; low = 0; } if (!c) low++; if (c && !old) len = low; old = c; } };
	run(S / 10);
	for (int b = 6; b < 8; b++) for (double s : {0.02, 0.1, 0.5, 2.0}) { falls = 0; t->joy1 = 1 << b; run((long)(s * S)); t->joy1 = 0; run(S / 5); printf("coin %d held %.2f s: %ld pulse of %.1f ms\n", b - 5, s, falls, len * 1000. / S); bad += falls != 1; }
	falls = 0; for (int i = 0; i < 5; i++) { t->joy2 = 64; run(S / 10); t->joy2 = 0; run(S / 10); } printf("five presses of 0.1 s, 0.1 s apart, on the second pad: %ld pulses\n", falls); bad += falls != 5;
	const int want[9][2] = {{0x10, 0}, {0x20, 0}, {0x40, 0}, {0x80, 0}, {1, 0}, {0, 1}, {0, 0}, {0, 0}, {0, 0}};   // right, left, down, up, start 1P, start 2P, coins, pause: bits of P1, P2 pulled low by the first pad
	for (int p = 0; p < 2; p++) for (int b = 0; b < 9; b++) { t->joy1 = p ? 0 : 1 << b; t->joy2 = p ? 1 << b : 0; run(10); int w1 = want[b][0], w2 = want[b][1]; if (p && b < 4) { w2 = w1; w1 = 0; }
		if ((t->in_p1 ^ 0xff) != w1 || (t->in_p2 ^ 0xff) != w2 || t->pause != (b == 8)) { bad++; printf("pad %d button %d: P1 %02x P2 %02x\n", p, b, t->in_p1, t->in_p2); } }
	t->joy1 = t->joy2 = 0; run(S / 5); for (int d = 0; d < 128; d++) for (int s = 0; s < 64; s++) { t->dsw = d; t->spare = s; run(1); if (t->in_dsw != (128 | d) || t->in_p1 != (0xf1 | (s & 7) << 1) || t->in_p2 != (0xf1 | (s >> 3) << 1)) bad++; }
	printf("faults: %ld\n", bad); return bad != 0;
}
