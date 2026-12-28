// Plays each sound by itself: writes one file per sound, 48077 Hz, s16le.   test_sound <folder>
#include "Vsound.h"
#include <cstdio>
#include <string>
int main(int argc, char **argv)
{
	struct { const char *name; int reg, bit; double on, len; } S[] = {
		{"extra", 0, 0, .83, 1.2}, {"death", 0, 1, 2, 3}, {"shot", 0, 2, .5, 1}, {"boss", 0, 3, 2, 2.3},
		{"swarm", 2, 0, 3, 3.5}, {"rocket", 2, 1, 1.67, 2}, {"hit", 2, 2, .5, 1}, {"dive", 2, 3, 2, 4}};
	for (auto &x : S) {
		auto *t = new Vsound; long clk = 0, sum = 0; int peak = 0; double sq = 0; long n = 0;
		auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++; };
		t->reset = 1; for (int i = 0; i < 50; i++) tick();
		t->reset = 0; t->sound2 = 0x11; for (int i = 0; i < 1000; i++) tick();
		FILE *f = fopen((std::string(argv[1]) + "/" + x.name + ".s16").c_str(), "wb"); clk = 0;
		while (clk < x.len * 10e6) {
			int v = clk < x.on * 10e6 ? 1 << x.bit : 0; t->sound1 = x.reg == 0 ? v : 0; t->sound3 = x.reg == 2 ? v : 0;
			tick(); sum += (short)t->audio;
			if (clk % 208 == 0) { short s = sum / 208; sum = 0; fwrite(&s, 2, 1, f); if (abs(s) > peak) peak = abs(s); sq += double(s) * s; n++; }
		}
		fclose(f); printf("%-7s peak %5d  rms %5.0f\n", x.name, peak, __builtin_sqrt(sq / n)); delete t;
	}
}
