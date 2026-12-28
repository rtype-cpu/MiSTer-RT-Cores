// The core as it is built, from power on.
// env: PC=address counts how often it runs in the second half, POKE=screen:address:value, SHORT, IN1, LOG
//   tb0 <rom> <frames> <play file or -> <out prefix or -> [flip] [fast] [dsw0 dsw1] [every n-th picture] [out.wav]
#include "Vquasar_board.h"
#include "Vquasar_board___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <vector>
typedef unsigned char u8;
#define S(n) r->quasar_board__DOT__##n
struct ev { int a, b, port, mask; };
int main(int c, char **v) {
	int frames = atoi(v[2]), flip = c > 5 ? atoi(v[5]) : 0, fast = c > 6 ? atoi(v[6]) : 0, every = c > 9 ? atoi(v[9]) : 1;
	static u8 rom[0x8800]; FILE *f = fopen(v[1], "rb"); if (!f || fread(rom, 1, sizeof rom, f) != sizeof rom) return 1; fclose(f);
	std::vector<ev> e; if (v[3][0] != '-') { f = fopen(v[3], "r"); char l[99]; int a, b, p; unsigned m; while (fgets(l, 99, f)) if (sscanf(l, "%d %d IN%d %x", &a, &b, &p, &m) == 4) e.push_back({a, b, p, (int)m}); fclose(f); }
	auto t = new Vquasar_board; auto r = t->rootp; int in1idle = getenv("IN1") ? strtol(getenv("IN1"), 0, 16) : 0xff;
	t->osd_flip = flip; t->fast = fast; t->short_blank = getenv("SHORT") != nullptr; t->dsw0 = c > 7 ? strtol(v[7], 0, 16) : 0x94; t->dsw1 = c > 8 ? strtol(v[8], 0, 16) : 0xC4; t->snd_sw = 0xb; t->reset = 1; t->in0 = 0xff; t->in1 = in1idle;
	auto clk = [&] { t->clk = !t->clk; t->eval(); };   // rtl1 works on both edges
	for (int i = 0; i < (int)sizeof rom; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; clk(); } t->rom_wr = 0; clk(); t->reset = 0;
	const int W = 236, H = 247; std::vector<u8> pic(W * H * 3); int fr = 0, x = 0, y = -1; bool ohb = 1, ovb = 1, ohs = 0, ovs = 0; long n = 0, hs_at = 0, vs_at = 0, hp = 0, vp = 0; int bad = 0;
	long mid = 0, midscr = 0, eff = 0, frops = 0, waits = 0, reads18 = 0; int olde = -1; std::vector<int16_t> w; double ws = 0; int lastcmd = -1; std::vector<int> ops; FILE *log = getenv("LOG") ? fopen(getenv("LOG"), "w") : nullptr;
	int idle_pc = getenv("PC") ? strtol(getenv("PC"), 0, 16) : -1; long pcs = 0;
	while (fr < frames) {
		bool ce = t->ce_pix; bool vis = S(v) >= 8 && S(v) < 255;
		if (S(cpu_wr) && S(cpu_mem)) { if (vis) { if (S(pvi_sel)) mid++; else if (S(scr_sel)) midscr++; } if (S(scr_sel) && S(page) == 3 && S(cpu_do) != olde) { olde = S(cpu_do); eff++; } }
		if (S(cpu_rd) && S(cpu_mem)) { if (S(pvi_sel)) waits++; if (S(scr_sel)) reads18++; if (S(cpu__DOT__state) == 0) { if (S(a) == idle_pc) pcs++; } }
		if (log && S(cpu_wr) && !S(cpu_mem) && !S(cpu_ext) && S(cpu_dc) && S(cpu_do) != lastcmd) { lastcmd = S(cpu_do); fprintf(log, "%d snd %02x\n", fr, lastcmd); }
		clk(); n++;
		if (n / 57272727. * 48000 >= ws) { w.push_back((int16_t)t->audio); ws++; }
		if (t->hsync && !ohs) { if (hs_at) { if (hp && n - hs_at != hp) bad++; hp = n - hs_at; } hs_at = n; } ohs = t->hsync;
		if (t->vsync && !ovs) { if (vs_at) vp = n - vs_at; vs_at = n; } ovs = t->vsync;
		if (ce) {
			bool hb = t->hblank, vb = t->vblank;
			if (!hb && !vb) { if (ohb || ovb) { if (y >= 0 && x != W) bad++; y++; x = 0; } if (y >= 0 && y < H && x < W) { u8 *p = &pic[(y * W + x) * 3]; p[0] = t->rgb >> 16; p[1] = t->rgb >> 8; p[2] = t->rgb; } x++; }
			if (vb && !ovb) {
				if (y != H - 1 && fr) bad++;
				if (v[4][0] != '-' && fr % every == 0) { char nm[200]; snprintf(nm, 200, "%s%05d.ppm", v[4], fr); FILE *o = fopen(nm, "wb"); fprintf(o, "P6 %d %d\n255\n", W, H); fwrite(pic.data(), 1, pic.size(), o); fclose(o); }
				y = -1; fr++; int pf, pa, pv; if (getenv("POKE") && sscanf(getenv("POKE"), "%d:%x:%x", &pf, &pa, &pv) == 3 && pf == fr) S(ram__DOT__mem)[pa & 1023] = pv;
				if (fr == frames / 2) pcs = 0; int k0 = 0, k1 = 0; for (auto &q : e) if (fr >= q.a && fr < q.b) (q.port ? k1 : k0) |= q.mask;
				t->in0 = k0 ^ 0xff; t->in1 = in1idle & ~k1;
			}
			ohb = hb; ovb = vb;
		}
	}
	printf("flip %d fast %d: %d screens; line %.3f kHz, screen %.2f Hz, %ld lines; faults %d; writes during the picture: objects %ld, screen %ld; effect switch %ld changes; object chip reads %ld, screen reads %ld; pc %ld\n", flip, fast, fr, 57272.727 / hp, 57272727.0 / vp, vp / hp, bad, mid, midscr, eff, waits, reads18, pcs);
	if (c > 10) { FILE *o = fopen(v[10], "wb"); uint32_t b = w.size() * 2; auto u = [&](uint32_t q, int l) { fwrite(&q, 1, l, o); }; fwrite("RIFF", 1, 4, o); u(b + 36, 4); fwrite("WAVEfmt ", 1, 8, o); u(16, 4); u(1, 2); u(1, 2); u(48000, 4); u(96000, 4); u(2, 2); u(16, 2); fwrite("data", 1, 4, o); u(b, 4); fwrite(w.data(), 1, b, o); fclose(o); }
}
