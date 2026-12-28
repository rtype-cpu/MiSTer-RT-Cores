// Plays the POKEY writes of a MAME run (mame_log.lua) on rtl/pokey.sv and rtl/sound.sv at MAME's
// POKEY clock: 1.2096 MHz is one step in 40 clocks of 48.384 MHz.
//   tb_replay mame.log out.s16 pictures      output: 48 kHz, 16 bits, mono
#include "Vreplay.h"
#include <cstdio>
#include <cstdlib>
int main(int argc, char **argv) {
	FILE *f = fopen(argv[1], "r"), *o = fopen(argv[2], "wb"); long end = atol(argv[3]) * 33600L * 24; auto *t = new Vreplay;
	long fr, tm; unsigned a, v; bool ok = false; auto next = [&]() { while ((ok = fscanf(f, "%ld %ld %x %x", &fr, &tm, &a, &v) == 4) && a < 0x3000) ; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->ce = 1; t->we0 = t->we1 = 0; tick(); tick(); t->reset = 0; next(); long at = 0, late = 0, n = 0;
	for (long c = 0; c < end; c++) {
		t->ce = c % 40 == 39; t->we0 = t->we1 = 0;
		if (t->ce && ok && tm * 24 <= c) { late = c - tm * 24 > late ? c - tm * 24 : late; t->addr = a & 15; t->din = v; (a >= 0x4000 ? t->we1 : t->we0) = 1; n++; next(); }
		tick(); if ((at += 48000) >= 48384000) { at -= 48384000; short s = t->audio; fwrite(&s, 2, 1, o); }
	}
	printf("writes %ld, latest %.1f us after MAME\n", n, late / 48.384); fclose(o); return 0;
}
