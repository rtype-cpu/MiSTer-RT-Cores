// The sound circuit alone: plays the writes to 3000 from a log of tb or MAME.
//   tb_sound log.wr out.s16 first_second last_second [clocks per second of the log]
#include "Vsound.h"
#include "verilated.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <vector>
struct W { uint32_t t; uint16_t a; uint8_t d, x; };
int main(int argc, char **argv)
{
	double hz = argc > 5 ? atof(argv[5]) : 1.5e6, from = atof(argv[3]), to = atof(argv[4]);
	FILE *f = fopen(argv[1], "rb"), *o = fopen(argv[2], "wb"); if (!f || !o) return 2;
	std::vector<W> w; W r; while (fread(&r, 8, 1, f) == 1) if ((r.a >> 10) == 12) w.push_back(r);
	auto *t = new Vsound; t->pause = 0; t->reset = 1; t->data = 0;
	size_t n = 0; double au = 0; const double CLK = 2e6;      // CLK_HZ of this build
	for (long c = 0; c < (to - from) * CLK; c++) {
		while (n < w.size() && w[n].t / hz <= from + c / CLK) t->data = w[n++].d;
		t->reset = c < 4;
		t->clk = 0; t->eval(); t->clk = 1; t->eval();
		if ((au += 48000 / CLK) >= 1) { au -= 1; short s = (short)t->audio; fwrite(&s, 2, 1, o); }
	}
	fclose(o); return 0;
}
