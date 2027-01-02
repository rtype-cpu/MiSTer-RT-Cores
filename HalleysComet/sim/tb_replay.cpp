// Feeds the writes recorded by capture.lua to the drawing circuit and compares its pictures
// with those of board_model.cpp.
//   tb_replay gfx.bin capture_folder model_folder [last_frame]
#include "Vblitter.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
int main(int c, char **v)
{
	std::vector<unsigned char> rom(0x20000);
	FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2;
	fclose(f);
	std::string dir = v[2]; std::string model = v[3]; int last = c > 4 ? atoi(v[4]) : 1 << 30;
	auto *t = new Vblitter; unsigned char pal[32] = {0};
	long clk = 0, busy = 0, worst = 0, n_hit = 0; std::vector<int> hits; int coll_bad = 0, coll_n = 0; int full = 0;
	auto tick = [&]() { t->clk = 0; t->eval(); t->cpal_d = pal[t->cpal_a & 31]; t->eval(); t->clk = 1; t->eval();
		clk++; if (t->hit) { hits.push_back(t->hit_id); n_hit++; } if (t->full) full++; };
	t->flip = getenv("FLIP") != nullptr;
	t->reset = 1; for (int i = 0; i < 0x20000; i++) { t->rom_wr = 1; t->rom_wa = i; t->rom_wd = rom[i]; tick(); }
	t->rom_wr = 0; for (int i = 0; i < 70000; i++) tick();
	t->reset = 0;
	f = fopen((dir + "/trace.txt").c_str(), "r"); char line[80]; int frames = 0, same = 0, bad = 0;
	long start = clk;
	while (fgets(line, 80, f)) {
		unsigned a, d, pc; int n;
		if (sscanf(line, "W %x %x %x", &a, &d, &pc) == 3) {
			if (a < 0x1000) { t->cpu_a = a; t->cpu_d = d; t->cpu_we = 1; tick(); t->cpu_we = 0; for (int i = 0; i < 95; i++) tick(); while (t->full) tick(); }
			else if (a >= 0xffc0) pal[a & 31] = d;
			else if (a == 0xff8e) t->scroll_yh = d;
			else if (a == 0xff9a) t->scroll_x = d;
			else if (a == 0xffa2) t->scroll_yl = d;
			else if (a == 0xffa3) t->scroll_r = d;
			else if (a == 0xffa0) t->bg_ctrl = ~d;
			else if (a == 0xffa1) t->priority_ctrl = ~d;
		}
		else if (sscanf(line, "R %x %x", &d, &pc) == 2) {
			if (pc != 0xb114 && pc != 0xb038 && pc != 0xb10d) continue;
			while (t->busy) tick();
			int e = 0; if (hits.size()) { e = hits.back(); hits.pop_back(); }
			coll_n++; if (e != (int)d) { if (coll_bad++ < 10) printf("frame %d hit %02x, should be %02x\n", frames, e, d); }
		}
		else if (sscanf(line, "F %d", &n) == 1) {
			frames = n; if (n > last) break;
			long s = clk; while (t->busy) tick(); if (clk - s > worst) worst = clk - s;
			hits.clear();
			char name[300]; snprintf(name, 300, "%s/h%05d.ppm", model.c_str(), n); FILE *p = fopen(name, "rb");
			if (!p) continue;
			t->compose = 1; tick(); t->compose = 0; tick(); while (t->busy) tick();
			std::vector<unsigned char> ref(256 * 240); if (!fread(ref.data(), 1, ref.size(), p)) {} fclose(p);
			int diff = 0, fx = -1, fy = -1, fo = 0, fr = 0;
			for (int y = 0; y < 240; y++) for (int x = 0; x < 256; x++) {
				t->show_y = y + 8; t->show_x = x; tick(); int b = t->show_d, q = ref[y * 256 + x];
				if (b != q && !diff++) { fx = x; fy = y + 8; fo = b; fr = q; }
			}
			if (diff) { if (bad++ < 15) printf("frame %d: %d pixels differ, first %d,%d %02x should be %02x\n", n, diff, fx, fy, fo, fr); }
			else same++;
		}
	}
	printf("%s: %d frames, %d pictures equal, %d different; hits %d reads, %d different; queue full %d clocks, longest wait at a frame end %ld clocks\n", dir.c_str(), frames, same, bad, coll_n, coll_bad, full, worst);
	return bad || coll_bad;
}
