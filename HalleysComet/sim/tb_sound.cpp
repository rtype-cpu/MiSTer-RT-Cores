// Runs the sound board alone with the sound commands of a board run. The sound goes through the MiSTer framework's
// usual output filter (sys/sys_top.v, 7.056 MHz) before it is written at 48 kHz: a tone with period 0 is 94 kHz.
//   tb_sound rom.bin board.log frames out.s16 [log of the register writes [clocks the ROM takes]]
#include "Vsound_board.h"
#include "Vsound_board___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int argc, char **argv)
{
	std::vector<unsigned char> rom(0x34000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	std::vector<std::pair<long, int>> cmd; f = fopen(argv[2], "r"); long c; unsigned a, d; while (fscanf(f, "%ld %x %x%*[^\n]", &c, &a, &d) == 3) if (a == 0xff8a) cmd.push_back({c, (int)d}); fclose(f);
	long total = atol(argv[3]) * 670720L; FILE *o = fopen(argv[4], "wb"), *log = argc > 5 ? fopen(argv[5], "w") : nullptr;
	auto *t = new Vsound_board; auto *r = t->rootp; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->run = 1;
	unsigned char seen = 0; int since = 0, delay = argc > 6 ? atoi(argv[6]) : 18; for (int i = 0; i < 1000; i++) tick();
	t->reset = 0; size_t n = 0; bool last = 0;
	const double g = 4258969 / 1099511627776.0, c1 = 6216759 / 2097152.0, c2 = -6143386 / 2097152.0, c3 = 2023767 / 2097152.0;
	double x1 = 0, x2 = 0, x3 = 0, y1 = 0, y2 = 0, y3 = 0; long part = 0; double unit = g * 8 / (1 - c1 - c2 - c3);
	for (long i = 0; i < total; i++) {
		t->command_wr = n < cmd.size() && cmd[n].first <= i; if (t->command_wr) t->command = cmd[n++].second;
		if (log && r->sound_board__DOT__wr && (r->sound_board__DOT__a & 0xf800) == 0x4800 && !last) fprintf(log, "%ld %04x %02x\n", i, r->sound_board__DOT__a, r->sound_board__DOT__cpu_do);
		last = r->sound_board__DOT__wr;
		if (t->rom_rd) { since = delay; seen = rom[0x30000 + (t->rom_a & 0x3fff)]; } else if (since && !--since) t->rom_q = seen;
		tick();
		if ((part += 7056) >= 39936) { part -= 39936; double x = (short)t->audio, y = g * (x + 3 * x1 + 3 * x2 + x3) + c1 * y1 + c2 * y2 + c3 * y3;
			x3 = x2; x2 = x1; x1 = x; y3 = y2; y2 = y1; y1 = y; }
		if (i % 832 == 0) { short s = y1 / unit; fwrite(&s, 2, 1, o); }
	}
	fclose(o); if (log) fclose(log); return 0;
}
