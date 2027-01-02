// The circuits of rtl/analog.sv alone: each one is struck once, a.raw = bass,
// b.raw = drums, c.raw = first and d.raw = second D/A filter, 48 kHz, 32 bit.
#include "Vanalog59.h"
#include <cstdio>
#include <cmath>
int main() {
	Vanalog59 t; long n = 0; unsigned r = 1; double ph = 0;
	FILE *f[4]; for (int i = 0; i < 4; i++) { char s[] = "a.raw"; s[0] += i; f[i] = fopen(s, "wb"); }
	t.reset = 1; t.bass_vol = 240; t.pause = 0;
	for (; n < 48000000 * 8L / 2; n++) {
		if (n == 1000) t.reset = 0;
		double s = n / 48e6; int slot = s * 2; double x = s - slot / 2.;      // half a second each
		auto hi = [&](int k, double a, double b) { return slot == k && x > a && x < b; };
		t.ioa = (hi(0, .05, 1) ? 0x80 : 0) | (hi(1, .05, 1) ? 8 : 0) | 0x33;
		t.iob = (hi(2, .05, 1) ? 0x80 : 0) | (hi(3, .05, .1) ? 8 : 0) | (slot == 4 && x > .05 && x < .1 ? 4 : 0) | 0x73;
		t.gate = hi(5, .01, .05) || hi(6, .01, .05); t.pc = slot >= 6 ? 0x1f : 0x0f;
		if (n % 2901 == 0) r = r >> 1 ^ (r & 1 ? 0x12000 : 0);
		t.noise = r >> 16 & 1; t.solo8 = n / 240000 & 1; t.solo16 = 0;
		ph += 2 * M_PI * 1000 * (slot + 1) / 48e6; t.dac1 = t.dac2 = 32 + 31 * sin(ph);
		t.clk = 0; t.eval(); t.clk = 1; t.eval();
		if (n % 1000 == 999) { int v[4] = { (int)(t.bass << 6) >> 6, (int)(t.drums << 6) >> 6, (int)(t.voice1 << 14) >> 14, (int)(t.voice2 << 14) >> 14 };
			for (int i = 0; i < 4; i++) fwrite(v + i, 4, 1, f[i]); }
	}
}
