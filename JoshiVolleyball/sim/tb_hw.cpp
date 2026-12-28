// The board as the FPGA gets it: 36 MHz, without the shortcuts for the simulation (SIM_FAST not defined), own timing.
// tb_hw rom.bin frames prefix: writes to <prefix>.log (clocks of 18 MHz from the first blanking), a picture every 25 to .ppm
#include "Vjosvolly_board.h"
#include "Vjosvolly_board___024root.h"
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
#define B(x) r->josvolly_board__DOT__##x
int main(int argc, char **argv)
{
	std::vector<unsigned char> rom(0x18c00); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2;
	long frames = atol(argv[2]); std::string p = argv[3]; auto *t = new Vjosvolly_board; auto *r = t->rootp;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->main_div = 3; t->samples = 1; t->dsw1 = t->dsw2 = t->in_a = t->in_b = t->in_c = 255; t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	for (int i = 0; i < 100; i++) tick(); t->reset = 0;
	FILE *lg = fopen((p + ".log").c_str(), "w"); std::vector<unsigned> img; bool pv = 1, pm = 0, ps = 0; long fr = 0, clk = 0, base = -1;
	while (fr < frames) {
		bool m = B(mou), s = B(sou); if (B(vbl_start) && base < 0) base = clk;
		if (m && !pm) fprintf(lg, "m %ld %x %02x\n", (clk - base) / 2, B(ma) & 255, B(mdo));
		if (s && !ps) fprintf(lg, "s %ld %x %02x\n", (clk - base) / 2, B(sa) & 255, B(sdo)); pm = m; ps = s;
		bool ce = t->ce_pix, vis = !t->hblank && !t->vblank, vb = t->vblank; unsigned g = t->rgb; tick(); clk++;
		if (!ce) continue;
		if (vis) img.push_back(g);
		if (vb && !pv) {
			if (img.size() == 57344 && fr % 25 == 0) { FILE *o = fopen((p + "_" + std::to_string(fr) + ".ppm").c_str(), "wb"); fprintf(o, "P6\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { unsigned c = img[(223 - x) * 256 + y]; unsigned char b[3] = {(unsigned char)((c >> 8 & 15) * 17), (unsigned char)((c >> 4 & 15) * 17), (unsigned char)((c & 15) * 17)}; fwrite(b, 1, 3, o); } fclose(o); }
			img.clear(); fr++; if (fr % 50 == 0) { printf("%ld\n", fr); fflush(stdout); fflush(lg); }
		}
		pv = vb;
	}
	fclose(lg); return 0;
}
