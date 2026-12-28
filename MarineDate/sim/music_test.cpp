// Plays notes and measures them: pitch by counting zero crossings, silence when off
#include "Vmusic.h"
#include "verilated.h"
#include <cstdio>
#include <cmath>
#include <cstdlib>
int main() {
	auto *t = new Vmusic; long clk = 0; int bad = 0;
	auto tick = [&]() { t->ce_pix = 1; t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++; };
	t->reset = 1; for (int i = 0; i < 300; i++) tick(); t->reset = 0;
	int notes[] = {0xa0, 0xa7, 0x80, 0x8c, 0x91, 0x9f, 0xc2};
	for (int on = 1; on >= 0; on--) for (int n : notes) {
		t->on = on; t->enable = 1; t->note = n; int peak = 0, up = 0; short last = 0; long f0 = 0, f1 = 0;
		for (long i = 0; i < 4993500 / 12; i++) { tick(); short a = t->audio; if (abs(a) > peak) peak = abs(a); if (last < 0 && a >= 0) { if (!f0) f0 = clk; else { f1 = clk; up++; } } last = a; }
		t->note = n & 0x7f; for (long i = 0; i < 4993500 / 12; i++) tick(); int tail = abs((short)t->audio);
		double f = up ? up * 4993500.0 / (f1 - f0) : 0, want = 523.251 * pow(2, ((n & 31) + ((n & 32) ? -12 : 0) + ((n & 64) ? 12 : 0)) / 12.0);
		bool ok = on ? fabs(f / want - 1) < 0.004 && peak > 4000 && tail < 60 : peak < 60; if (!ok) bad++;
		printf("on %d note %02x: %.1f Hz, wanted %.1f, peak %d, after the note %d %s\n", on, n, f, want, peak, tail, ok ? "ok" : "BAD");
	}
	printf("%d bad\n", bad); return bad;
}
