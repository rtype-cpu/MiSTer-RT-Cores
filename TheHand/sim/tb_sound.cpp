// tb_sound rom out.txt cmd...: sends each sound command, writes the speech samples and the noise bit
#include "Vsound.h"
#include "Vsound___024root.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c, char **v) {
	std::vector<unsigned char> rom(0xC000); FILE *f = fopen(v[1], "rb"); if (fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2;
	auto *t = new Vsound; auto *r = t->rootp; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; tick(); t->reset = 0; tick();
	FILE *o = fopen(v[2], "w");
	for (int i = 3; i < c; i++) {
		int cmd = strtol(v[i], 0, 16); t->cmd = cmd; t->cmd_we = 1; tick(); t->cmd_we = 0; long n = 0; while (!t->busy && n < 3000000) { tick(); n++; }
		fprintf(o, "cmd %02x wait %ld\n", cmd, n); bool z = true; long k = 0;
		while (t->busy) { bool nz = r->sound__DOT__hd38880__DOT__ck8 == 0; tick(); if (nz && !z && t->busy) { fprintf(o, "%d %d\n", (short)r->sound__DOT__hd38880__DOT__out, r->sound__DOT__hd38880__DOT__noise >> 1 & 1); k++; } z = nz; }
		printf("cmd %02x: starts after %ld clocks, %ld samples, %.2f s\n", cmd, n, k, k / 8000.);
	}
}
