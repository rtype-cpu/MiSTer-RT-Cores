// tb_mix rom log out.s16 first last: plays the sound commands of a tb log ("frame 6005 value") at 48 kHz
#include "Vsound.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c, char **v) {
	std::vector<unsigned char> rom(0xC000); FILE *f = fopen(v[1], "rb"); if (fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2;
	std::vector<std::pair<long,int>> ev; FILE *l = fopen(v[2], "r"); long fr; unsigned a, d; while (fscanf(l, "%ld %x %u", &fr, &a, &d) == 3) if (a == 0x6005) ev.push_back({fr, (int)d});
	long first = atol(v[4]), last = atol(v[5]);
	auto *t = new Vsound; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; tick(); t->reset = 0; tick();
	FILE *o = fopen(v[3], "wb"); size_t e = 0; long n = 0;
	for (fr = first; fr < last; fr++) {
		while (e < ev.size() && ev[e].first <= fr) { if (ev[e].first == fr) { t->cmd = ev[e].second; t->cmd_we = 1; tick(); n++; t->cmd_we = 0; } e++; }
		for (long k = 0; k < 811008; k++) { tick(); if (++n % 1000 == 0) { short s = t->audio; fwrite(&s, 2, 1, o); } }
	}
	fclose(o);
}
