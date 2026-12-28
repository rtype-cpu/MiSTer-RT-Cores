// tb_sound out.s16 [game] < events: "ms register value" per line, "ms end" last. 82.77 kHz samples.
#include "Vsound.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
int main(int c, char **v) {
	Vsound *t = new Vsound; FILE *o = fopen(v[1], "wb"); t->game = c > 2 ? atoi(v[2]) : 0; t->fire_high = c > 3;
	long n = 0; char l[100];
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval();
		if (++n % 256 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, o); } };
	while (fgets(l, 100, stdin)) {
		double ms = atof(l); while (n < ms * 21190) tick();
		unsigned r, d; if (sscanf(l, "%*f %x %x", &r, &d) != 2) break;
		t->din = d; t->wr1 = r == 6; t->wr2 = r == 7; tick(); t->wr1 = t->wr2 = 0;
	}
	fclose(o);
}
