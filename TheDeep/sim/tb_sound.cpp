// The sound board alone, given the sound codes from a log of cap.lua. tb_sound <rom.bin> <writes.log> <out.s16> <seconds>
// The clock is 24 MHz here instead of 48, the chips keep their own speeds.
#include "Vsound_board.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
int main(int argc, char **argv) {
	auto *t = new Vsound_board; FILE *f = fopen(argv[1], "rb"); std::vector<unsigned char> rom(0xA6000); if (fread(rom.data(), 1, rom.size(), f) != rom.size()) return 1; fclose(f);
	std::vector<std::pair<double, int>> codes; char l[200], k[20]; double s; unsigned v;
	f = fopen(argv[2], "r"); while (fgets(l, 200, f)) if (sscanf(l, "%lf %19s %x", &s, k, &v) == 3 && !strcmp(k, "snd")) codes.push_back({s, v}); fclose(f);
	FILE *o = fopen(argv[3], "wb"); long end = atof(argv[4]) * 24e6; size_t c = 0;
	auto edge = [&](long n) {
		t->ce_cpu = (n & 3) == 2; t->ce_ym = (n & 7) == 0;
		t->clk = t->step_clk = t->bus_clk = 0; t->eval(); t->clk = t->step_clk = t->bus_clk = 1; t->eval();
	};
	t->reset = 1; for (int i = 0; i < 0x8000; i++) { t->rom_wr = 1; t->dl_a = i; t->dl_d = rom[0x8000 + i]; edge(i); } t->rom_wr = 0;
	t->reset = 0;
	for (long n = 0; n < end; n++) {
		t->code_wr = 0; if (c < codes.size() && n >= codes[c].first * 24e6) { t->code_wr = 1; t->code = codes[c++].second; }
		edge(n); if (n % 500 == 499) { short a = t->audio; fwrite(&a, 2, 1, o); }
	}
	fclose(o); return 0;
}
