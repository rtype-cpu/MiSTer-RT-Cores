// snd_tb <mame log with WIN=1> <out prefix> : replays MAME's main program into the sound board, writes its port writes and its sound
#include "Vsnd_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
#include <string>
int main(int argc, char **argv)
{
	if (argc < 3) return 2;
	FILE *f = fopen(argv[1], "r"); if (!f) return 2; std::string p = argv[2];
	FILE *lg = fopen((p + ".log").c_str(), "w"), *au = fopen((p + ".s16").c_str(), "wb");
	auto *t = new Vsnd_top; char l[200], k[20]; long at = 0, clk = 0; unsigned a = 0, d = 0; int kind = 0; bool more = true;
	auto next = [&]() { while ((more = fgets(l, 200, f))) { if (sscanf(l, "%ld %19s %x %x", &at, k, &a, &d) != 4) { if (strstr(l, "frame") && sscanf(l, "%ld", &at) == 1) { kind = 0; return; } continue; }
		if (!strcmp(k, "main") || !strcmp(k, "win")) { kind = k[0] == 'm' ? 1 : 2; return; } } };
	next(); t->reset = 1; long late = 0;
	while (more) {
		t->reset = clk < 20; t->io_wr = 0; t->win_wr = 0;
		if (clk >= at && clk >= 20) { if (kind) { if (clk > at + 8) late++; t->a = a; t->d = d; t->io_wr = kind == 1; t->win_wr = kind == 2; if (kind == 1) fprintf(lg, "%ld main %02x %02x\n", clk, a & 255, d); } next(); }
		t->eval();
		if (t->sn_w) fprintf(lg, "%ld snd %02x %02x\n", clk, t->sn_a & 255, t->sn_d);
		t->clk = 1; t->eval(); t->clk = 0; t->eval(); clk++;
		if (clk % 800 == 0) { short x = (short)t->audio; fwrite(&x, 2, 1, au); }
	}
	printf("%ld clocks, %ld writes more than 8 clocks late\n", clk, late); fclose(lg); fclose(au);
}
