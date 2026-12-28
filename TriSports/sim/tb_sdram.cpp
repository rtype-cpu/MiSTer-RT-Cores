// tb_sdram: all four users of the memory controller ask at random, also while it is written; every word is compared. tb_sdram <million clocks> <seed>
#include "Vsdr_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c, char **v) {
	auto *t = new Vsdr_top; auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); }; srand(atoi(v[2])); auto R = [](int n) { return (int)(((unsigned)rand() >> 4) % n); };
	std::vector<unsigned char> m(0xE8000); t->init = 1; for (int i = 0; i < 20; i++) clk(); t->init = 0; while (!t->ready) clk();
	long bad[4] = {0}, cnt[4] = {0}, N = atol(v[1]) * 1000000, ld = 0; bool full = 0; int romw = 0, sndw = 0, rmax = 0, smax = 0, ra = 0, sa = 0, sgap = 20, spg = 0; int pn = -1; int dly = 0; bool got = 0;
	for (long n = 0; n < N || !full; n++) {
		clk(); t->rom_req = 0; t->snd_req = 0;
		// the answers: what is compared must have been written before
		if (romw) { romw++; if (got) { got = 0; if (romw > rmax) rmax = romw; int w = m[ra * 2] << 8 | m[ra * 2 + 1]; if (full) { cnt[0]++; bad[0] += t->rom_q != w; } romw = 0; } else if (t->tag == 1) got = 1; }
		if (sndw) { sndw++; }
		if (t->spr_ack) { t->spr_req = 0; pn = t->spr_addr; }
		if (t->spr_we && pn >= 0) { int x = 0x40000 + pn * 16 + t->spr_n * 2; if (full) { cnt[2]++; bad[2] += t->spr_q != (m[x] << 8 | m[x + 1]); } if (t->spr_n == 7) pn = -1; }
		if (!romw && R(4) == 0) { ra = R(0x20000); t->rom_addr = ra; t->rom_req = 1; romw = 1; }
		if (--sgap == 0) { sgap = 20; if (sndw) { if (full) { cnt[1]++; bad[1] += t->snd_q != m[0xC0000 + sa]; } } sa = R(0x28000); t->snd_addr = sa; t->snd_req = 1; sndw = 1; }
		if (!t->spr_req && pn < 0 && R(20) == 0) { t->spr_req = 1; t->spr_addr = R(0x8000); }
		if (t->wr_ack) { t->wr_req = 0; m[t->wr_addr] = t->wr_data; ld++; dly = R(R(3) ? 4 : 60); }
		else if (!t->wr_req && !full && dly-- <= 0) { if (ld == 0xE8000) full = 1; else { t->wr_req = 1; t->wr_addr = ld; t->wr_data = rand() >> 7; } }
		(void)smax; (void)spg;
	}
	printf("%ld bytes written while the others read; program %ld words, %ld wrong, longest wait %d; sound %ld, %ld wrong; pictures %ld, %ld wrong\n", ld, cnt[0], bad[0], rmax, cnt[1], bad[1], cnt[2], bad[2]); t->final(); return bad[0] || bad[1] || bad[2];
}
