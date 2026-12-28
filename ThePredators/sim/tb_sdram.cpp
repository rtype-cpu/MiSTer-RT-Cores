// SDRAM controller with a simple model of the chip: random reads against what was written
#include "Vsdram_tb.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main() { auto *t = new Vsdram_tb; long n = 0, rmax = 0, vmax = 0, bad = 0, reads = 0, vecs = 0; auto W = [](unsigned a) { return (unsigned char)(a * 7 + (a >> 8) * 13 + (a >> 16) * 91); };
	auto clk = [&] { t->clk = 1; t->eval(); t->clk = 0; t->eval(); n++; };
	t->init = 1; clk(); t->init = 0; while (!t->ready) clk();
	for (unsigned a = 0; a < 0x60000; a++) { t->wr_addr = a; t->wr_data = W(a); t->wr_req = 1; do clk(); while (!t->wr_ack); t->wr_req = 0; if (!(rand() & 3)) clk(); }
	long rs = 0, vs = 0; bool rp = 0, vp = 0; int okc = -1; unsigned ra = 0, va = 0;
	for (long i = 0; i < 3000000; i++) {
		t->rom_req = 0;
		if (!rp && rand() % 12 == 0) { ra = rand() & 0xffff; t->rom_addr = ra; t->rom_req = 1; rp = 1; rs = n; okc = -1; }
		if (!vp && rand() % 5 == 0) { va = rand() & 0xffff; t->vec_addr = va; t->vec_req = 1; vp = 1; vs = n; }
		clk();
		if (rp && !t->rom_req) { if (okc < 0 && t->rom_ok) { okc = 0; if (n - rs > rmax) rmax = n - rs; } else if (okc >= 0) okc++;
			if (okc == 2) { if (t->rom_q != (W(ra*2) << 8 | W(ra*2+1))) bad++; reads++; rp = 0; } }
		if (vp && t->vec_ok) { unsigned b = 0x20000 + va * 4, w = W(b) | W(b+1) << 8 | W(b+2) << 16 | (unsigned)W(b+3) << 24; if (t->vec_q != w) bad++; vecs++; if (n - vs > vmax) vmax = n - vs; vp = 0; t->vec_req = 0; }
	}
	printf("%ld program reads, longest %ld clocks to rom_ok; %ld vectors, longest %ld clocks; %ld wrong; chip errors %d\n", reads, rmax, vecs, vmax, bad, t->errors); return bad || t->errors; }
