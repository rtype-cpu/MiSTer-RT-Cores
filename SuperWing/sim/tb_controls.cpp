// Test of controls.sv: every button of both pads, upright and cocktail, and coins held for 0.1, 0.5 and 2 s
#include "Vcontrols.h"
#include <cstdio>
#include <cstdlib>
static Vcontrols *t; static int bad = 0, n = 0;
static void run(long k) { for (long i = 0; i < k; i++) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); } }
static void want(const char *w, int i, unsigned a, unsigned b) { n++; if (a != b) { bad++; printf("%s %d: %x, should be %x\n", w, i, a, b); } }
int main(int argc, char **) {   // with an argument: only the pauses
	t = new Vcontrols; t->joy1 = t->joy2 = 0; t->cocktail = 0; t->reset = t->stopped = 0; run(5); want("rest", 0, t->in_p1 << 8 | t->in_p2, 0xffff);
	if (argc < 2) {
	//             right left down up lf rf shoot tilt s1 s2 c1 c2 pause payout; port 1 in the high byte
	unsigned one[] = {0x0200, 0x0400, 0x0100, 0, 0x0400, 0x0200, 0x0100, 0x0008, 0x2000, 0x1000, 0x8000, 0x0080, 0, 0x0800};
	unsigned two[] = {0x0002, 0x0004, 0x0001, 0, 0x0004, 0x0002, 0x0001, 0x4000, 0x2000, 0x1000, 0x8000, 0x0080, 0, 0x0800};
	for (int c = 0; c < 2; c++) for (int p = 0; p < 2; p++) for (int i = 0; i < 14; i++) {
		t->cocktail = c; auto &j = p ? t->joy2 : t->joy1; j = 1 << i; run(5);
		want(c ? "cocktail" : "upright", p * 100 + i, (t->in_p1 << 8 | t->in_p2) ^ 0xffff, c && p ? two[i] : one[i]); want("pause", i, t->pause, i == 12);
		j = 0; run(10000000); want("up", i, t->in_p1 << 8 | t->in_p2, 0xffff);
	}
	const long S = 49152000;
	for (int slot = 0; slot < 2; slot++) for (double s : {0.02, 0.1, 0.5, 2.0}) {
		long low = 0, edges = 0; bool o = 0; t->joy1 = 1 << (10 + slot); for (long i = 0; i < (long)((s + 0.3) * S); i++) { if (i == (long)(s * S)) t->joy1 = 0; run(1); bool q = !((slot ? t->in_p2 : t->in_p1) & 0x80); low += q; edges += q && !o; o = q; }
		printf("coin %d held %.2f s: %ld pulse of %.3f s\n", slot + 1, s, edges, low / (double)S); want("coin pulses", slot, edges, 1); want("coin length", slot, low, 4915200); run(5000000);
	}
	}
	// coins and pauses at random moments, not faster than the game can take them: every press must give one whole pulse of game time, none during the pause may begin or end
	srand(5); for (int slot = 0; slot < 2; slot++) {
		long press = 0, pulses = 0, wrong = 0, moved = 0, len = 0, gap = 1 << 30, inpause = 0, npause = 0; bool o = 0; long pn = 1000, cn = 5000;
		for (long i = 0; press < 60 || i < cn + 60000000; i++) {
			if (i == pn && press < 60) { t->stopped = !t->stopped; npause += t->stopped; pn = i + 1 + rand() % 3000000; } if (press >= 60) t->stopped = 0;
			if (i == cn && press < 60) { bool d = !(t->joy1 >> (10 + slot) & 1); t->joy1 = d ? 1 << (10 + slot) : 0; press += d; inpause += d && t->stopped; cn = i + 1 + (d ? 500 + rand() % 3000000 : 18000000 + rand() % 12000000); } if (press >= 60 && i == cn) t->joy1 = 0;
			bool st = t->stopped; run(1); bool q = !((slot ? t->in_p2 : t->in_p1) & 0x80); static bool st1 = 0;
			if (q != o) { if (st && st1) moved++; if (q) { pulses++; if (gap < 4915200) wrong++; len = 0; } else { if (std::abs(len - 4915200) > 1) wrong++; gap = 0; } }
			if (!st) (q ? len : gap)++; o = q; st1 = st;
		}
		printf("coin %d with %ld pauses: %ld presses (%ld in a pause), %ld pulses, wrong length or gap %ld, changed in a pause %ld\n", slot + 1, npause, press, inpause, pulses, wrong, moved);
		want("coins in all", slot, pulses, press); want("whole pulses", slot, wrong, 0); want("still in a pause", slot, moved, 0);
	}
	printf("controls: %d checks, %d wrong\n", n, bad); return bad != 0;
}
