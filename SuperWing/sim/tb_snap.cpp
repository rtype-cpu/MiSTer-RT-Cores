// Draws the memory MAME logged at the end of each picture and compares it with the picture MAME made of it
//   snap rom.bin <folder of MAME> step [turn] [prefix for the first wrong picture]
#include "Vsuperwng_board.h"
#include "Vsuperwng_board___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
#define B(x) r->superwng_board__DOT__##x
typedef unsigned char u8;
static unsigned rgb(u8 p) {
	int R = (p & 1) * 0x21 + (p >> 1 & 1) * 0x47 + (p >> 2 & 1) * 0x97, G = (p >> 3 & 1) * 0x21 + (p >> 4 & 1) * 0x47 + (p >> 5 & 1) * 0x97, L = (p >> 6 & 1) * 0x52 + (p >> 7) * 0xad;
	return R << 16 | G << 8 | L;
}
int main(int argc, char **argv)
{
	std::string d = argv[2]; int step = atoi(argv[3]); bool turn = argc > 4 && atoi(argv[4]);
	auto *t = new Vsuperwng_board; auto *r = t->rootp;
	std::vector<u8> rom(0x12040); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	auto tick = [&]() { bool c = t->cpu_step, k = t->snd_step; t->clk = 0; t->cpu_clk = 0; t->snd_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->snd_clk = k; t->eval(); };
	t->reset = 1; t->turn = turn; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	t->reset = 0; t->pause = 1; while (!B(stop)) tick();
	std::vector<std::pair<int, int>> regs; int fl = 0, tb = 0; char s[100];
	f = fopen((d + "/log.txt").c_str(), "r"); while (fgets(s, 100, f)) { char k; long long c; unsigned a, v; if (sscanf(s, "%c %lld %x %x", &k, &c, &a, &v) != 4) continue; if (k == 'F') regs.push_back({fl, tb}); if (k == 'm' && a == 0xa183) fl = ~v & 1; if (k == 'm' && a == 0xa182) tb = !!v; } fclose(f);
	FILE *mp = popen(("gzip -dc " + d + "/pix.gz").c_str(), "r"), *mr = popen(("gzip -dc " + d + "/ram.gz").c_str(), "r");
	std::vector<u8> px(229376), m(9728), prev(9728); long n = 0, bad = 0, dots = 0, flips = 0, banks = 0; int pf = 0, pb = 0;
	for (long k = 0; k < (long)regs.size(); k++) {
		bool ok = fread(px.data(), 1, px.size(), mp) == px.size() && fread(m.data(), 1, m.size(), mr) == m.size(); if (!ok) break;
		// at its call k MAME hands out the picture it drew from the memory of call k - 1
		std::swap(m, prev); if (!k) continue;
		if (k > 1 && k % step == 0) {
			for (int i = 0; i < 2048; i++) { B(coderam__DOT__mem)[i] = m[4096 + i]; B(attrram__DOT__mem)[i] = m[6144 + i]; } B(flip) = regs[k - 1].first; B(tile_bank) = regs[k - 1].second;
			flips += regs[k - 1].first; banks += regs[k - 1].second;
			while (!t->vblank) tick(); while (t->vblank) tick();
			std::vector<unsigned> img; while (!t->vblank) { bool c = t->ce_pix, hb = t->hblank; u8 q = t->prom_q; tick(); if (c && !hb) img.push_back(rgb(q)); }
			long b = 0; int x0 = 0; if (turn) std::reverse(img.begin(), img.end());
			if (img.size() != 57344) { printf("size %zu\n", img.size()); return 1; }
			for (int i = 0; i < 57344; i++) if (img[i] != unsigned(px[i*4] | px[i*4+1] << 8 | px[i*4+2] << 16)) { if (!b) x0 = i; b++; }
			n++; if (b) { if (bad < 10) printf("picture %ld: %ld dots, first x %d y %d ours %06x MAME %02x%02x%02x\n", k, b, x0 & 255, (x0 >> 8) + 16, img[x0], px[x0*4+2], px[x0*4+1], px[x0*4]); bad++; dots += b; }
		}
	}
	printf("%s: pictures drawn from MAME's memory %ld, equal %ld, different %ld (%ld dots); with flip %ld, second character bank %ld\n", d.c_str(), n, n - bad, bad, dots, flips, banks);
	return 0;
}
