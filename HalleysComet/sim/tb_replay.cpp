// Feeds the writes recorded by capture.lua to the drawing circuit and compares the pictures.
//   tb_replay gfx.bin capture_folder [last_frame]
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
	std::string dir = v[2]; int late = getenv("LATE") ? atoi(getenv("LATE")) : 1; int last = c > 3 ? atoi(v[3]) : 1 << 30;
	auto *t = new Vblitter; unsigned char pal[32] = {0};
	long clk = 0, busy = 0, worst = 0, n_hit = 0; std::vector<int> hits; int coll_bad = 0, coll_n = 0; int full = 0;
	bool pens = getenv("PENS") != nullptr;   // pictures with colour numbers instead of colours
	auto tick = [&]() { t->clk = 0; t->eval(); t->pal_d = pens ? t->pal_a & 31 : pal[t->pal_a & 31]; t->cpal_d = pens ? t->cpal_a & 31 : pal[t->cpal_a & 31]; t->upal_d = pal[t->upal_a & 31]; t->eval(); t->clk = 1; t->eval();
		clk++; if (t->hit) { hits.push_back(t->hit_id); n_hit++; } if (t->full) full++; };
	t->see_through = getenv("SEE") != nullptr;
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
			else if (a == 0xff8e) t->scroll_y0 = d;
			else if (a == 0xff9a) t->scroll_x0 = d;
			else if (a == 0xffa2) t->scroll_y1 = d;
			else if (a == 0xffa3) t->scroll_x1 = d;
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
			char name[300]; snprintf(name, 300, "%s/%05d.bgra", dir.c_str(), n + late); FILE *p = fopen(name, "rb");
			if (!p) continue;
			// MAME turns colour numbers into colours when it hands out the picture, one frame
			// after it was drawn: use the colours of that moment.
			long here = ftell(f); unsigned char keep[32]; memcpy(keep, pal, 32);
			while (fgets(line, 80, f) && line[0] != 'F') if (sscanf(line, "W %x %x", &a, &d) == 2 && a >= 0xffc0) pal[a & 31] = d;
			fseek(f, here, SEEK_SET);
			t->compose = 1; tick(); t->compose = 0; tick(); while (t->busy) tick(); for (int i = 0; i < 61500; i++) tick();
			memcpy(pal, keep, 32);
			std::vector<unsigned char> ref(256 * 240 * 4), out(256 * 240 * 3); if (!fread(ref.data(), 1, ref.size(), p)) {} fclose(p);
			int diff = 0, fx = -1, fy = -1, fo = 0, fr = 0;
			for (int y = 0; y < 240; y++) for (int x = 0; x < 256; x++) {
				t->show_y = y + 8; t->show_x = x; tick(); int b = t->show_d, i = b >> 6 & 3;
				int R = ((b >> 2 & 12) | i) * 17, G = ((b & 12) | i) * 17, B = ((b << 2 & 12) | i) * 17; auto *q = &ref[(y * 256 + x) * 4];
				auto *o = &out[(y * 256 + x) * 3]; o[0] = R; o[1] = G; o[2] = B;
				if (q[0] != B || q[1] != G || q[2] != R) { if (!diff++) { fx = x; fy = y + 8; fo = R << 16 | G << 8 | B; fr = q[2] << 16 | q[1] << 8 | q[0]; } }
			}
			if (diff) { if (bad++ < 15) { printf("frame %d: %d pixels differ, first %d,%d %06x should be %06x\n", n, diff, fx, fy, fo, fr);
				snprintf(name, 300, "%s/diff_%05d.ppm", dir.c_str(), n); p = fopen(name, "wb"); fprintf(p, "P6 256 240 255\n"); fwrite(out.data(), 1, out.size(), p); fclose(p); } }
			else same++;
		}
	}
	printf("%s: %d frames, %d pictures equal, %d different; hits %d reads, %d different; queue full %d clocks, longest wait at a frame end %ld clocks\n", dir.c_str(), frames, same, bad, coll_n, coll_bad, full, worst);
	return bad || coll_bad;
}
