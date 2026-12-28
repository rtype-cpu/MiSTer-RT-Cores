// replay rom.bin mame_prefix out_prefix every : draws the memory of every n-th frame of a MAME run with the core's picture part
// a fifth argument: the colour memory of the frame, all else of the frame before. MAME draws colour numbers and turns them into colours a frame later.
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <fstream>
#define V(x) r->top__DOT__video__DOT__##x
typedef std::vector<unsigned char> bytes;
int main(int argc, char **argv)
{
	if (argc < 5) return 2;
	bytes rom(0x26000, 0); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	std::string in = argv[2], p = argv[3], line; long every = atol(argv[4]), n = 0, pics = 0;
	auto *t = new Vtop; auto *r = t->rootp; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	struct Part { unsigned char *m; int n; };
	std::vector<Part> parts = {{&V(spr_ram0__DOT__mem)[0], 0x400}, {&V(spr_ram1__DOT__mem)[0], 0x400}, {&V(spr_ram2__DOT__mem)[0], 0x400}, {&V(pal_ram0__DOT__mem)[0], 0x400}, {&V(pal_ram1__DOT__mem)[0], 0x400},
		{&V(vid_ram__DOT__mem)[0], 0x800}, {&V(col_ram__DOT__mem)[0], 0x800}, {&V(txt_ram__DOT__mem)[0], 0x800}};
	std::ifstream l(in + ".log"), m(in + ".ram", std::ios::binary); FILE *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	bytes st(0x3400), regs(20), old, img, last, st0(0x3400), regs0(20); bool mix = argc > 5; do { tick(); } while (!t->s_frame);
	while (std::getline(l, line)) {
		long T; char k[16]; unsigned a, d; if (sscanf(line.c_str(), "%ld %15s %x %x", &T, k, &a, &d) != 4) continue;
		if (!strcmp(k, "reg")) { if (a < 0xcd00) regs[a & 15] = d; else regs[a >> 8 == 0xce ? 16 : 17] = d; }
		if (!strcmp(k, "lat")) { if (a == 0xc000) regs[18] = d & 1; if (a == 0xc007) regs[19] = d & 1; }
		if (strcmp(k, "frame")) continue;
		m.read((char *)st.data(), st.size()); bytes st1 = st, regs1 = regs;
		if (mix) { st = st0; regs = regs0; memcpy(&st[0xc00], &st1[0xc00], 0x800); }
		bytes now(st.begin(), st.begin() + 0x2c00); now.insert(now.end(), regs.begin(), regs.end());
		if (++n % every == 0 && now != old) {
			old = now; int q = 0; for (auto &e : parts) { memcpy(e.m, &st[q], e.n); q += e.n; }
			for (int i = 0; i < 16; i++) V(scroll)[i] = regs[i];
			V(fg_scroll) = regs[16]; V(fg_bank) = regs[17] & 3; t->spr_buf = regs[18]; t->flip = regs[19]; img.clear();
			for (long i = 0; i < 256 * 384 * 8; i++) { bool ce = t->ce_pix; tick(); if (ce && !t->hblank && !t->vblank) { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); } }
			if (img.size() != 256 * 224 * 4) fprintf(stderr, "replay %ld: %zu pixels\n", n, img.size() / 4);
			if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
		}
		fprintf(ix, "%ld\n", n % every ? -1 : pics - 1); st = st0 = st1; regs = regs0 = regs1;
	}
	fclose(rw); fclose(ix);
}
