// Tests rtl/sound.sv: silence at the start, and tones against the same circuit worked out with
// floating point numbers (two RC networks, high-pass, clipping).
#include "Vsound.h"
#include <cstdio>
#include <cmath>
#include <algorithm>
static Vsound *t; static int bad = 0, n = 0;
static void tick() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); }
static void is(const char *what, int m, bool ok, double a, double b) { n++; if (!ok) { bad++; printf("FAIL %s %d: %.0f, not %.0f\n", what, m, a, b); } }
int main() {
	t = new Vsound; t->reset = 1; tick(); t->reset = 0; int top = 0;
	for (int i = 0; i < 2000000; i++) { tick(); top = std::max(top, abs((int16_t)t->audio)); } is("silence", 0, top <= 1, top, 0);
	const double r[4] = {90e3, 26.5e3, 8.05e3, 3.4e3}, dt = 32 / 48.384e6; double v[2] = {1, 1}, dc = 1, old[4] = {};
	struct { int a, b, half; } z[] = {{0xF, 0, 24192}, {0x8, 0x8, 5000}, {0xFFFF, 0xFFFF, 20000}, {0x1, 0, 3000}, {0, 0xF0F0, 60000}, {0x4321, 0x8765, 1500}};
	for (auto &q : z) { double worst = 0, big = 0;
		for (long i = 0; i < 4000000; i++) {
			bool on = i / q.half & 1; t->vol0 = on ? q.a : 0; t->vol1 = on ? q.b : 0;
			tick();
			if (i % 32 == 31) { double s = 0; for (int c = 0; c < 2; c++) { double g = 0; int w = c ? t->vol1 : t->vol0; for (int k = 0; k < 16; k++) if (w >> k & 1) g += 1e3 / r[k & 3]; v[c] += (1 - v[c] - v[c] * g) * dt / 47e-6; s += v[c] / 2; }
				double node = s - dc; dc += node * dt / 4.7e-3;
				double want = std::max(-32768., std::min(32767., node * 33554432. * (1/512. + 1/2048. + 1/4096.)));
				for (int k = 3; k; k--) old[k] = old[k - 1]; old[0] = want;      // the core may be up to 3 steps (2 us) late
				double d = 1e9; for (double x : old) d = std::min(d, fabs(x - (int16_t)t->audio));
				if (i > 200000) { worst = std::max(worst, d); big = std::max(big, fabs(want)); } }
		}
		printf("volumes %04x %04x: loudest %.0f, largest difference %.0f\n", q.a, q.b, big, worst); is("tone", q.a, worst < 40 + big * 0.03, worst, 0);
	}
	printf("%d checks, %d failed\n", n, bad); return bad != 0;
}
