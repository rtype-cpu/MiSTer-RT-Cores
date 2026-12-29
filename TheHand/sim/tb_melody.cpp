// tb_melody out.s16 seconds: the tune at 24 kHz
#include "Vmelody.h"
#include <cstdio>
#include <cstdlib>
int main(int c, char **v) {
	auto *t = new Vmelody; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; tick(); t->reset = 0; t->start = 1; tick(); t->start = 0; FILE *f = fopen(v[1], "wb");
	for (long i = 1; i <= atol(v[2]) * 48000000L; i++) { tick(); if (i % 2000 == 0) { short s = t->out; fwrite(&s, 2, 1, f); } }
	fclose(f);
}
