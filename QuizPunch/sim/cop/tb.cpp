// The protection block of Quiz Punch 2 alone: requests as the Z80 makes them. tb <u2a> <trace from request> [bytes, r = read ...]
#include "Vprotection.h"
#include "Vprotection___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
int main(int c, char **v)
{
	auto *t = new Vprotection; auto *r = t->rootp; unsigned char rom[1024]; FILE *f = fopen(v[1], "rb"); if (fread(rom, 1, 1024, f) != 1024) return 1;
	long clk = 0; int req = 0, from = atoi(v[2]), ph = 0; auto tick = [&]() { t->clk = t->mcu_clk = 0; t->pre = 1; t->eval(); t->ce = (++ph % 48) == 0; t->clk = t->mcu_clk = 1; t->pre = 0;
		if (t->ce && !r->protection__DOT__quarter && req >= from) printf("%03X a%X b%X%X sio%X so%d sk%d si%d cs%d c%d skip%d %s\n", r->protection__DOT__cop__DOT__pc, r->protection__DOT__cop__DOT__a, r->protection__DOT__cop__DOT__br, r->protection__DOT__cop__DOT__bd, r->protection__DOT__cop__DOT__sio, r->protection__DOT__cop_so, r->protection__DOT__cop_sk, r->protection__DOT__ee_do, r->protection__DOT__cop_d & 1, r->protection__DOT__cop__DOT__c, r->protection__DOT__cop__DOT__skip, r->protection__DOT__cop__DOT__second ? "2nd" : "");
		t->eval(); clk++; };
	t->second = 1; t->reset = 1; for (int i = 0; i < 128; i++) { t->nv_wr = 1; t->nv_addr = i; t->nv_din = getenv("NV") ? i ^ 0x5a : 0xff; tick(); } t->nv_wr = 0;
	for (int i = 0; i < 1024; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 99; i++) tick(); t->reset = 0; while (!t->wait_n) tick(); for (int i = 0; i < 6500000; i++) tick();   // the game asks much later, too
	for (int i = 3; i < c; i++) { req++; for (int k = 0; k < 600; k++) tick(); bool rd = !strcmp(v[i], "r"); t->io = 1; t->io_wr = !rd; if (!rd) t->din = strtol(v[i], 0, 16); long s = clk; do tick(); while (!t->wait_n && clk - s < 5000000); for (int k = 0; k < 20; k++) tick(); if (rd) printf("read %02X\n", t->dout); else printf("write %s\n", v[i]); if (clk - s >= 5000000) printf("no answer\n"); t->io = 0; }
}
