// Sound board alone, fed with the commands of a MAME recording.
// usage: tb_sound <image> <regs.txt of MAME> <outdir> <seconds> [frq]
// Lines of regs.txt: "time cmd" made by sound_cmds.py
#include "Vsound_board.h"
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
int main(int argc, char **argv) {
	std::vector<uint8_t> rom(0x40000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 1; fclose(f);
	struct C { double t; int d; }; std::vector<C> c; f = fopen(argv[2], "r"); C k; while (fscanf(f, "%lf %x", &k.t, &k.d) == 2) c.push_back(k); fclose(f);
	std::string out = argv[3]; uint64_t end = atof(argv[4]) * 48e6;
	auto *t = new Vsound_board; uint64_t n = 0; auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++; };
	t->reset = 1; t->pause = 0; t->frq = argc > 5 ? atoi(argv[5]) : 25; t->tick60 = 0; t->cmd_we = 0;
	for (int i = 0x10000; i < 0x1c000; i++) { t->rom_wr = 1; t->rom_a = i; t->rom_d = rom[i]; clk(); }
	t->rom_wr = 0; for (int i = 0; i < 300; i++) clk(); t->reset = 0; n = 0;
	FILE *snd = fopen((out + "/snd.txt").c_str(), "w"), *raw = fopen((out + "/snd.raw").c_str(), "wb");
	size_t i = 0; bool u = false;
	while (n < end) {
		t->tick60 = n % 811008 == 0; t->cmd_we = 0;
		if (i < c.size() && n >= c[i].t * 48e6) { t->cmd = c[i].d; t->cmd_we = 1; i++; }
		clk();
		if (t->dbg_wr) { int a = t->dbg_addr;
			if (t->dbg_io) fprintf(snd, "%.7f io %04X %02X\n", n / 48e6, a & 255, t->dbg_data);
			else if ((a & 0xff00) == 0xc000) fprintf(snd, "%.7f w %04X %02X\n", n / 48e6, a, t->dbg_data); }
		if (t->undoc && !u) { u = true; printf("undocumented instruction near %04X at %.5f\n", t->dbg_addr, n / 48e6); }
		if (n % 1000 == 0) { int16_t s = t->audio; fwrite(&s, 2, 1, raw); }
	}
	fclose(snd); fclose(raw); return 0;
}
