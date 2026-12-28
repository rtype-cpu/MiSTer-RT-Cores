// Runs the board and writes pictures, memory and outputs like mame_frames.lua.
//   tb rom.bin game frames out_prefix [key=value ...]
//   keys: dsw in0 in1 in2 (as the program reads them), joy pot usejoy (MiSTer controls), hadj vadj flip p2up overlay, short=<1 or 2> (shorter picture),
//         rndpos=<seed> (H and V Position change at random moments), coin=<file> (lines "second length": Coin through the MiSTer controls at any moment),
//         pause reset, rndpause=<seed> (Pause at random moments; paused pictures are not counted), script=<file>, quiet=1 (no files, only checks), pics=<n> keeps every nth picture as .ppm
// script lines: "frame name value"
// Files: .px every picture, one byte a pixel; .ram 1800-1fff and 4000-5fff per picture;
//        .wr one bit per video byte written during that picture; .log outputs; .vw every picture memory write (0), output (1) and end of picture (2) with its clock
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <algorithm>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 5) return 2;
	int game = atoi(argv[2]); bool dora = game == 3; int H = dora ? 240 : 216;
	std::map<std::string, long> o = {{"v128", 4},{"dsw", dora ? 0xff : 0x04},{"in0",0xff},{"in1", dora ? 0xff : game ? 0x65 : 0x80},{"in2", game ? 0x65 : 0x80}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 5; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x8000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	std::vector<std::pair<long,long>> coins; int CDc = o.count("cd") ? o["cd"] : 4;
	for (int i = 5; i < argc; i++) if (!strncmp(argv[i], "coin=", 5)) { std::ifstream f(argv[i] + 5); double a, b; if (!f) return 2; while (f >> a >> b) coins.push_back({(long)(a * 2433000 * CDc), (long)((a + b) * 2433000 * CDc)}); }
	size_t ci = 0; long nextpos = 0, npos = 0, incoin = 0, edgebad = 0, unstable = 0; unsigned hold = 0; std::vector<unsigned> pre, post;
	long frames = atol(argv[3]); std::string p = argv[4]; bool quiet = o["quiet"];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->game = game; t->dsw = o["dsw"]; t->i0 = o["in0"]; if (dora) t->i0 = (o["in0"] & 0x1f) | (o["dsw"] & 0xe0); t->i1 = o["in1"]; t->i2 = o["in2"];
		t->joy = o["joy"]; t->pot = o["pot"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->shorter = o["short"]; t->pause = o["pause"];
		t->reset = o["reset"]; t->flip = o["flip"]; t->p2_upright = o["p2up"]; t->overlay = o["overlay"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	t->int_at = o["int"]; t->v128_at = o["v128"];
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	const int CD = o.count("cd") ? o["cd"] : 4;                  // clocks per processor clock
	for (int i = 0; i < CD * 8; i++) tick();
	for (long i = 0; i < o["lead"]; i++) tick();
	t->reset = 0;
	FILE *lg = fopen((p + ".log").c_str(), "w"), *px = 0, *rm = 0, *wr = 0, *wlog = 0;
	auto put = [&](long tm, unsigned ad, unsigned d, unsigned kind) { unsigned char q[12]; memcpy(q, &tm, 8); q[8] = ad; q[9] = ad >> 8; q[10] = d; q[11] = kind; if (wlog) fwrite(q, 1, 12, wlog); };
	if (!quiet) { px = fopen((p + ".px").c_str(), "wb"); rm = fopen((p + ".ram").c_str(), "wb"); wr = fopen((p + ".wr").c_str(), "wb"); wlog = fopen((p + ".vw").c_str(), "wb"); }
	std::vector<unsigned char> img, col, w(1024, 0); long fr = 0, clk = 0, gclk = 0, nextp = 0, halts = 0, stood = 0, lhs = 0, lvs = 0; bool phs = 0, pvs = 0, pio = 0, pw = 0;
	std::map<long, long> hps, vps, hw, vw; std::map<long, long> dl, ld; long dots = 0, dlines = 0; long hsr = 0, vsr = 0, bad = 0, acks = 0, lastack = 0, maxgap = 0, resets = -1, pc0 = 0; bool pm1 = 0, pack = 0; long same = 0, longest = 0, badpx = 0;
	std::vector<unsigned char> last;
	while (fr < frames) {
		bool ce = t->ce_pix, fe = t->frame;
		if (o["rndpause"] && clk >= nextp) { if (!clk) srand(o["rndpause"]); else { t->pause = !t->pause; halts += t->pause; incoin += t->pause && (t->joy & 0x80); } nextp = clk + 1000 + (long)(rand() / (RAND_MAX + 1.0) * (t->pause ? 16 : o["every"] ? o["every"] : 60) * CD * 40560); }
		if (o["rndpos"] && clk >= nextpos) { if (!clk) srand(o["rndpos"]); else { t->h_adj = rand() >> 8 & 15; t->v_adj = rand() >> 8 & 15; t->shorter = rand() >> 8 & 3; npos++; } nextpos = clk + 1 + (long)(rand() / (RAND_MAX + 1.0) * 0.6 * CD * 40560); }
		if (coins.size()) { while (ci < coins.size() && clk >= coins[ci].second) ci++; t->joy = (o["joy"] & ~0x80L) | (ci < coins.size() && clk >= coins[ci].first ? 0x80 : 0); }
		if (ce && !t->hblank && !t->vblank) pre.push_back(t->rgb);
		bool stand = B(halted); tick(); clk++; gclk += !stand;
		unsigned a = B(a);
		bool io = B(io_wr), mw = B(mem_wr);
		if (io && !pio) put(gclk, a & 255, B(dout), 1);
		if (mw && !pw && a >= 0x4000 && a < 0x6000) put(gclk, a, B(dout), 0);
		if (io && !pio) fprintf(lg, "%ld io %02x %02x\n", gclk / CD, a & 255, B(dout));
		if (mw && !pw && a >= 0x4000 && a < 0x6000) w[(a & 0x1fff) >> 3] |= 1 << (a & 7);
		if (mw && !pw && !((a >= 0x1800 && a < 0x2000) || (a >= 0x4000 && a < 0x6000))) bad++;
		pio = io; pw = mw;
		bool ack = !B(iorq_n) && !B(m1_n); if (ack && !pack) { acks++; maxgap = std::max(maxgap, clk - lastack); lastack = clk; } pack = ack;
		bool m1 = !B(m1_n) && !B(mreq_n); if (m1 && !pm1 && a == 0) resets++; pm1 = m1;
		if (!ce && t->rgb != hold) unstable++;
		hold = t->rgb; if (ce && !t->hblank && !t->vblank) post.push_back(t->rgb);
		if (fe) { if (fr > 1 && pre != post) edgebad++; pre.clear(); post.clear(); }
		if (ce) {
			if (t->hsync && !phs) { if (lhs) hps[clk - lhs]++; lhs = clk; } if (!t->hsync && phs) hw[clk - lhs]++;
			if (t->vsync && !pvs) { if (lvs) vps[clk - lvs]++; lvs = clk; } if (!t->vsync && pvs) vw[clk - lvs]++;
			phs = t->hsync; pvs = t->vsync;
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) badpx++;
			if (!t->hblank && !t->vblank) dots++; else if (dots) { dl[dots]++; dots = 0; dlines++; }
			if (!t->hblank && !t->vblank) { unsigned c = t->rgb; img.push_back((c >> 23 & 1) | (c >> 15 & 1) << 1 | (c >> 7 & 1) << 2); if (o["pics"]) { col.push_back(c >> 16); col.push_back(c >> 8); col.push_back(c); } }
		}
		if (fe) { if (vps.size()) ld[dlines + (dots > 0)]++; dlines = dots ? -1 : 0; }
		if (fe && stand) { stood++; img.clear(); col.clear(); }
		else if (fe) {
			if (fr > 1 && (long)img.size() != 256 * H) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size());
			img.resize(256 * H);
			if (img == last) { if (++same > longest) longest = same; } else { same = 0; last = img; }
			if (!quiet) { fwrite(img.data(), 1, img.size(), px); fwrite(&r->top__DOT__board__DOT__ram__DOT__mem[0], 1, 2048, rm); fwrite(&r->top__DOT__board__DOT__vram__DOT__mem[0], 1, 8192, rm); fwrite(w.data(), 1, 1024, wr); }
			if (o["pics"] && fr % o["pics"] == o["pics"] - 1) { char n[300]; snprintf(n, 300, "%s_%05ld.ppm", p.c_str(), fr); FILE *q = fopen(n, "wb"); fprintf(q, "P6 256 %d 255\n", H); col.resize(256 * H * 3); fwrite(col.data(), 1, col.size(), q); fclose(q); }
			std::fill(w.begin(), w.end(), 0); img.clear(); col.clear();
			put(gclk, fr & 0xffff, 0, 2);
			fprintf(lg, "%ld frame %ld\n", gclk / CD, fr);
			fr++;
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			bool keep = t->pause; int kh = t->h_adj, kv = t->v_adj, ks = t->shorter; apply(); if (o["rndpos"]) { t->h_adj = kh; t->v_adj = kv; t->shorter = ks; } if (o["rndpause"]) t->pause = keep;
		}
	}
	auto show = [](const char *n, std::map<long,long> &m) { printf("%s", n); for (auto &i : m) printf(" %ld (%ld times)", i.first, i.second); printf("\n"); };
	show("clocks per line:", hps); show("clocks per picture:", vps); show("hsync width:", hw); show("vsync width:", vw); show("dots in a line of the picture:", dl); show("lines of dots in a picture:", ld);
	printf("sync inside the picture %ld, writes outside RAM %ld, interrupts taken %ld in %ld pictures, longest gap %.2f pictures, restarts %ld, longest still picture %ld frames\n",
		badpx, bad, acks, fr, maxgap / (CD * 40560.0), resets, longest);
	printf("pixel edge: pictures different before and after it %ld, colour changes between two edges %ld\n", edgebad, unstable);
	if (npos) printf("%ld position changes at random moments\n", npos);
	if (halts) printf("%ld pauses began while Coin was held; ", incoin);
	if (halts) printf("paused %ld times at random moments, %ld pictures stood still\n", halts, stood);
	fclose(lg); if (!quiet) { fclose(px); fclose(rm); fclose(wr); fclose(wlog); }
}
