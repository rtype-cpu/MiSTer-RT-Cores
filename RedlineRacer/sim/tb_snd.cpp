// tb_snd snd.bin log.txt(of cap.lua, SND=1) outdir rules(1 = MAME's): the sound board alone gets the main program's commands of the MAME run at their times.
// log: d clk converter loudness sample | p clk address data mask | r clk answer     clk = 14.318 MHz
#include "Vsnd186.h"
#include "Vsnd186___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
int main(int c, char **v)
{
	auto *t = new Vsnd186; auto *r = t->rootp; std::vector<unsigned char> rom(0x20000); FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, 0x20000, f) != 0x20000) return 1; fclose(f);
	struct E { long t; int k, d; }; std::vector<E> ev; char l[200]; f = fopen(v[2], "r"); if (!f) return 2; long end = 0;
	while (fgets(l, 200, f)) { long a; int o, d; if (sscanf(l, "m %ld %x %x", &a, &o, &d) == 3) { if (o == 0xf0 || o == 0xf2 || o == 0xf4) ev.push_back({a, o, d}); } else if (sscanf(l, "F %ld", &a) == 1) end = a; }
	fclose(f); std::string dir = v[3]; FILE *lg = fopen((dir + "/snd.txt").c_str(), "w"), *au = fopen((dir + "/audio.s16").c_str(), "wb");
	t->as_mame = atoi(v[4]); t->reset = 1; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	for (int i = 0; i < 0x20000; i++) { t->rom_we = 1; t->rom_wa = i; t->rom_wd = rom[i]; tick(); } t->rom_we = 0;
	for (int i = 0; i < 100; i++) tick(); t->reset = 0; size_t p = 0; double as = 0; int o_r = -1;
#define S(x) r->snd186__DOT__##x
	for (long n = 0; n < end; n++) {
		while (p < ev.size() && ev[p].t <= n) { auto &e = ev[p++]; if (e.k == 0xf0) t->ctl = e.d; else if (e.k == 0xf2) t->cmd = (t->cmd & 0xff00) | e.d; else t->cmd = (t->cmd & 0xff) | e.d << 8; }
		t->clk = 0; t->eval();
		if (S(wr) && !S(io) && S(a) >= 0x1000 && S(a) < 0x1400) fprintf(lg, "p %ld %04x %04x %04x\n", n, (int)S(a) & 0xfffe, (int)S(dout), (S(be) & 1 ? 0xff : 0) | (S(be) & 2 ? 0xff00 : 0));
		t->clk = 1; t->eval();
		if (t->dac_we) fprintf(lg, "d %ld %d %02x %02x\n", n, t->dac_info >> 16, t->dac_info >> 8 & 255, t->dac_info & 255);
		if ((as += 48000 / 14318181.818) >= 1) { as -= 1; short s = t->audio; fwrite(&s, 2, 1, au); }
	}
	fclose(lg); fclose(au); printf("%zu commands, %ld clocks\n", ev.size(), end); return 0;
}
