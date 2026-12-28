// Draws MAME's video RAM with the video module and compares the pictures.
// usage: tb_video <image> <capture folder> <frame>:<bgcolor hex>:<scroll hex>:<flip> ...
#include "Vvideo.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
typedef std::vector<uint8_t> V;
static V load(const std::string &n) { V v; FILE *f = fopen(n.c_str(), "rb"); if (!f) return v; int c; while ((c = fgetc(f)) >= 0) v.push_back(c); fclose(f); return v; }
int main(int argc, char **argv) {
	V rom = load(argv[1]); std::string dir = argv[2]; bool turn = getenv("TURN") != 0;
	auto *t = new Vvideo; uint8_t *fg = 0, *bg = 0, *sp = 0; V F, B, S; static V Z(4096); fg = bg = sp = Z.data();
	uint16_t fa = 0; uint8_t ba = 0, sa = 0;
	auto clk = [&] { t->clk = 0; t->eval(); fa = t->fg_a; ba = t->bg_a; sa = t->sp_a; t->clk = 1; t->eval();
		t->fg_tile = fg[fa * 4 + 1]; t->fg_attr = fg[fa * 4 + 3]; t->bg_q = bg[ba * 2] << 8 | bg[ba * 2 + 1]; t->sp_q = sp[sa * 2] << 8 | sp[sa * 2 + 1]; };
	t->reset = 1; t->flip = 0; t->turn = turn;
	for (int i = 0x1e000; i < 0x40000; i++) { t->rom_wr = 1; t->rom_a = i; t->rom_d = rom[i]; clk(); }
	t->rom_wr = 0; clk(); t->reset = 0;
	int bad = 0, n = 0;
	for (int k = 3; k < argc; k++) {
		int fr, bc, sc, fl = 0; sscanf(argv[k], "%d:%x:%x:%d", &fr, &bc, &sc, &fl); char b[32]; snprintf(b, 32, "/f%05d_", fr); std::string p = dir + b;
		V X = load(p + "pix_256x208.raw"); F = load(p + "fg.bin"); B = load(p + "bg.bin"); S = load(p + "spr.bin"); if (X.empty()) continue;
		fg = F.data(); bg = B.data(); sp = S.data(); t->flip = fl; t->bgcolor = bc; t->scroll_x = sc >> 8; t->scroll_y = sc & 255;
		int x = 0, y = -1, hb = 1, seen = 0, diff = 0, fx = -1, fy = -1; bool vb = true; V out(256 * 208 * 3);
		// one whole picture that starts after these registers were set
		while (!t->vblank) clk();
		while (seen < 2) { clk(); if (!t->ce_pix) continue;
			if (!t->hblank && !t->vblank) { if (vb) { y = -1; vb = false; seen = 1; } if (hb) { x = 0; y++; }
				int X0 = turn ? 255 - x : x, Y0 = turn ? 207 - y : y; uint8_t *q = &X[(Y0 * 256 + X0) * 4]; int c = t->rgb, r = (c >> 8) * 17, g = (c >> 4 & 15) * 17, bl = (c & 15) * 17;
				uint8_t *o = &out[(y * 256 + x) * 3]; o[0] = r; o[1] = g; o[2] = bl;
				if (q[2] != r || q[1] != g || q[0] != bl) { if (!diff) fx = x, fy = y; diff++; } x++; }
			hb = t->hblank; if (t->vblank && seen == 1) seen = 2; }
		n++; if (diff) { bad++; printf("  frame %d: %d pixels differ, first at %d,%d\n", fr, diff, fx, fy); if (getenv("PPM")) { FILE *f = fopen((p + "core.ppm").c_str(), "wb"); fprintf(f, "P6 256 208 255\n"); fwrite(out.data(), 1, out.size(), f); fclose(f); } }
	}
	printf("%s: %d of %d pictures equal\n", dir.c_str(), n - bad, n);
}
