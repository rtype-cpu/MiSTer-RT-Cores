// Runs the board and writes pictures, sound (s16le, 48 kHz) and port writes in the same form as cap.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dswa dswb sys p1 p2 (as the program reads them), joy0 joy1 usejoy test, mame busy fast pause reset hadj vadj shorten
//         rndpause=<seed> (pauses at random times, not counted in the files; use it without mame)
//         load=1 (through the loading port), raster=1 (pictures from the video output), script=<file>
// script lines: "frame name value"
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <set>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dswa",0xe7},{"dswb",0xff},{"p1",255},{"p2",255},{"sys",255},{"mame",1},{"irqlag",-8},{"nmilag",-8}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom; FILE *f = fopen(argv[1], "rb"); if (!f) { fprintf(stderr, "rom\n"); return 2; }
	for (int c; (c = fgetc(f)) != EOF;) rom.push_back(c); fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw_a = o["dswa"]; t->dsw_b = o["dswb"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"];
		t->joy_0 = o["joy0"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->test = o["test"];
		t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->shorten = o["shorten"]; t->pause = o["pause"]; t->reset = o["reset"];
		t->as_mame = o["mame"]; t->fast_blit = o["fast"]; t->use_busy = o["busy"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->rlat = o["rlat"]; t->reset = 1;
	while (!t->ram_ready) tick();
	if (o["load"]) for (size_t i = 0; i < rom.size(); i++) {
		t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; do tick(); while (t->rom_wait);
	} else {
		for (int i = 0; i < 65536; i++) { B(main_rom__DOT__mem)[i] = rom[i]; B(voice_rom__DOT__mem)[i] = rom[65536 + i]; }
		for (size_t i = 131072; i < rom.size(); i += 2) r->top__DOT__chip__DOT__mem[(i - 131072) / 2] = rom[i] | rom[i + 1] << 8;
		B(pic_top) = rom.size() - 131072;
	}
	if (o["mame"]) for (int i = 0; i < 65536; i++) B(layer1__DOT__mem)[i] = B(layer2__DOT__mem)[i] = 0xffff;
	// for MAME's rules: clocks from the reset to the first tick of 60 Hz and of the NMI counter
	if (o["mame"]) { B(frame_from) = o["irqlag"] > 0 ? 2000000 - 3 * o["irqlag"] : 0 - 3 * o["irqlag"]; B(nmi_div_from) = (0 - o["nmilag"]) & 511; }
	for (int i = 0; i < 1000 || (B(ydiv) & 15) || (B(div) & 3); i++) tick();
	apply(); t->reset = 0; if (o.count("lag")) B(busy_lag) = o["lag"];
	if (o["resets"]) {
		// resets=<pairs> seed=<n>: own timing. Each pair: a reset at a random moment after the start-up, and one during a start-up.
		// Every second one waits until a word is on its way. Each word that the blitter takes is compared with the ROM.
		if (o["spoil"]) for (size_t i = 0; i < (rom.size() - 131072) / 2; i += 1000) r->top__DOT__chip__DOT__mem[i] ^= 1;     // does the test see faults?
		srand(o["seed"]); std::set<size_t> good, all; long words = 0, wrong = 0, inflight = 0, n = 0, came = 0, extra = 0, low = 999; long fr = 0;
		auto step = [&]() {
			int st = B(blitter__DOT__st); if (B(irq_tick)) t->leap = 0; else t->leap = !(B(div) & 3) && !(B(ydiv) & 3) && (st == 0 || (st == 2 && !B(blitter__DOT__due))) && !B(active) && !t->reset;
			t->clk = 0; t->eval();
			if (st == 1 && B(blitter__DOT__rom_ok) && !t->reset) {
				size_t a = (size_t)(B(blitter__DOT__a) >> 1) * 2 + 131072; unsigned w = a + 1 < rom.size() ? rom[a] | rom[a + 1] << 8 : 0xffff;
				words++; if (w != B(blitter__DOT__rom_q)) wrong++;
			}
			bool vb = B(irq_tick) && !t->reset; t->clk = 1; t->eval(); if (vb) fr++; return vb;
		};
		auto picture = [&]() {
			std::string s; s.reserve(122880 * 3);
			for (int y = 0; y < 240; y++) for (int x = 0; x < 512; x++) {
				bool fl = !B(flip); int yy = fl ? 255 - (y + 8) : y + 8, xx = fl ? 511 - x : x, y2 = (yy + B(scroll)) & 255;
				unsigned a = B(layer1__DOT__mem)[yy << 8 | xx >> 1], b = B(layer2__DOT__mem)[y2 << 8 | xx >> 1], h = xx & 1 ? 0 : 8;
				unsigned d = b >> h & 255; if (d == 255) d = a >> h & 255;
				s += (char)(B(show) ? B(palette_lo__DOT__mem)[d] & 15 : 0); s += (char)(B(show) ? B(palette_hi__DOT__mem)[d] : 0);
			}
			return std::hash<std::string>()(s);
		};
		auto run = [&](long frames) { fr = 0; while (fr < frames) step(); };
		auto reset = [&](bool busy) {
			for (long i = rand() % 700000; i; i--) step();
			if (busy) for (long i = 0; i < 20000000 && !B(active); i++) step();
			inflight += B(active); t->leap = 0; t->reset = 1; for (long i = 1 + rand() % 3000; i; i--) step(); t->reset = 0;
		};
		auto boot = [&](std::set<size_t> *to) { fr = 0; int hit = 0; std::set<size_t> h; while (fr < 621) if (step() && fr >= 560) { size_t q = picture(); h.insert(q); if (to) to->insert(q); hit += good.count(q); } if (!to) { low = std::min<long>(low, hit); came += hit >= 40; } return hit; };
		{ fr = 0; while (fr < 700) if (step() && fr >= 540) good.insert(picture()); }
		printf("first start: %zu title pictures\n", good.size());
		for (long k = 0; k < o["resets"]; k++) {
			long m = rand() % 380; if (k) run(m); reset(k & 1); n++; int h1 = boot(0);
			reset(0); extra++; long e = rand() % 480; run(e); reset(~k & 1); n++; int h2 = boot(0);
			printf("pair %ld: %ld pictures after the title, title in %d of 62; at picture %ld of the start-up, title in %d of 62\n", k, m, h1, e, h2); fflush(stdout);
		}
		long diff = 0; for (int i = 0; i < 65536; i++) diff += (B(main_rom__DOT__mem)[i] != rom[i]) + (B(voice_rom__DOT__mem)[i] != rom[65536 + i]);
		for (size_t i = 131072; i < rom.size(); i += 2) diff += r->top__DOT__chip__DOT__mem[(i - 131072) / 2] != (rom[i] | rom[i + 1] << 8);
		printf("RESULT resets %ld, came up %ld, fewest title pictures %ld of 62, more resets to begin a start-up %ld, with a word on its way %ld, words %ld, wrong %ld, differences in memory at the end %ld\n", n, came, low, extra, inflight, words, wrong, diff);
		return wrong || diff || came != n;
	}
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	const size_t PIC = 512 * 240; std::vector<unsigned> img(PIC), last; std::vector<unsigned> scan;
	long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, early = 0, badsize = 0, solid = 0, holes = 0, turns = 0; bool wasflip = B(flip); bool phs = 0, pvs = 0; double nexts = 0;
	auto frame = [&]() {
		if (o["raster"]) { if (scan.size() != PIC) badsize++; img = scan; img.resize(PIC); scan.clear(); }
		else for (int y = 0; y < 240; y++) for (int x = 0; x < 512; x++) {
			bool fl = !B(flip); int yy = fl ? 255 - (y + 8) : y + 8, xx = fl ? 511 - x : x, y2 = (yy + B(scroll)) & 255;
			unsigned a = B(layer1__DOT__mem)[yy << 8 | xx >> 1], b = B(layer2__DOT__mem)[y2 << 8 | xx >> 1], s = xx & 1 ? 0 : 8;
			unsigned d = b >> s & 255; if (d == 255) d = a >> s & 255;
			unsigned R = B(palette_lo__DOT__mem)[d] & 15, G = B(palette_hi__DOT__mem)[d] >> 4, Bl = B(palette_hi__DOT__mem)[d] & 15;
			img[y * 512 + x] = B(show) ? (R << 16 | G << 8 | Bl) * 17 : 0;
		}
		if (img != last) { fwrite(img.data(), 4, PIC, rw); last = img; pics++; }
		bool drawing = o["mame"] ? B(blitter__DOT__st) != 0 : B(blit_busy);
		fprintf(ix, "%ld %d\n", pics - 1, drawing); fprintf(lg, "%.3f frame %04lx 00\n", clk / 40.0, fr); fr++;
		auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
		apply();
	};
	const bool raster = o["raster"], leap = !raster && !(o.count("leap") && !o["leap"]);
	long longleft = 0; long irqs = 0, nmis = 0, wall = 0, pauses = 0, badline = 0, badpic = 0, seen = 0; unsigned rnd = o["rndpause"]; const bool rp = rnd; long left = 20000000;
	auto random = [&](long n) { rnd = rnd * 1103515245u + 12345u; return (long)((unsigned long)(rnd >> 1) * n >> 31); };
	// coins=<seed>: presses of 0.02 to 2 s on both coin buttons at random moments; the board counts with bit 1 of port b0
	std::vector<std::pair<long, int>> coin; std::vector<double> held; size_t ci = 0; int counter = 0, before = 0; bool wasb0 = false; std::vector<int> got;
	if (o["coins"]) { srand(o["coins"]); double at = 12; for (double d : {0.02, 0.03, 0.05, 0.1, 0.2, 0.5, 1.0, 2.0}) for (int k = 0; k < 6; k++) {
		at += 0.35 + rand() % 1000 * 0.0001; coin.push_back({(long)(at * 40e6), 64 << (k & 1)}); held.push_back(d); at += d; coin.push_back({(long)(at * 40e6), 0}); } coin.push_back({(long)((at + 0.35) * 40e6), 0}); }
	while (fr < frames) {
		if (ci < coin.size() && clk >= coin[ci].first) { if (!(ci & 1)) { if (ci) got.push_back(counter - before); before = counter; } t->joy_1 = o["joy1"] = coin[ci].second; ci++; }
		if (B(out) && (B(a) & 0xf0) == 0xb0) { bool c = B(dout) & 2; if (c && !wasb0) counter++; wasb0 = c; }
		if (longleft > 0 && (longleft -= t->leap ? 4 : 1) <= 0) left = 0;
		if (rp && --left < 0) { t->pause = o["pause"] = !t->pause; if (t->pause) pauses++; left = t->pause ? (pauses == 40 && o["longpause"] ? -1 : random(4000000)) : random(12000000); if (left < 0) { longleft = 420000000; left = 1L << 40; } }
		if (B(out)) { unsigned a = B(a) & 255; fprintf(lg, "%.3f out %02x %02x\n", clk / 40.0, a, B(dout)); if (a == 0x25 && B(blit_busy)) early++; }
		// four clocks in one when nothing goes on between the clock enables
		// MAME turns only layer 2 when the program turns the screen; the picture memory of layer 1 is changed here to look the same
		if (o["mame"] && B(flip) != wasflip) {
			auto &m = B(layer1__DOT__mem);
			for (int i = 0; i < 32768; i++) { unsigned a = m[i], b = m[i ^ 65535]; m[i] = (b >> 8 | b << 8) & 65535; m[i ^ 65535] = (a >> 8 | a << 8) & 65535; }
			turns++;
		}
		wasflip = B(flip);
		int st = B(blitter__DOT__st);
		if (st == 4 && B(blitter__DOT__on1) && !(B(layers) & 4)) { solid++; if (B(clut1) == 255 || B(clut2) == 255) holes++; }
		t->leap = leap && !(B(div) & 3) && !(B(ydiv) & 3) && (st == 0 || (st == 2 && !B(blitter__DOT__due))) && !B(active);
		if (!o["mame"] && B(irq_tick)) t->leap = 0;      // a pause begins and ends here
		t->clk = 0; t->eval(); bool vb = B(irq_tick) && B(run), ce = t->ce_out;
		if (raster && ce && !t->hblank && !t->vblank) scan.push_back(t->rgb);      // what is there just before ce_out, as the MiSTer framework takes it
		bool go = B(run); int i0 = B(irq), n0 = B(nmi); if (go) clk += t->leap ? 4 : 1; if (go || t->pause || B(hold)) wall += t->leap ? 4 : 1; t->clk = 1; t->eval(); irqs += B(irq) && !i0; nmis += B(nmi) && !n0;
		if (go && clk >= nexts) { short x = (short)t->audio; fwrite(&x, 2, 1, au); nexts += 40e6 / 48e3; }
		if (ce) {
			if (t->hsync && !phs) { hp = wall - lhs; lhs = wall; if (seen > 3 && hp != 2560) badline++; }
			if (t->vsync && !pvs) { vp = wall - lvs; lvs = wall; if (++seen > 3 && vp != 675840) badpic++; }
			phs = t->hsync; pvs = t->vsync;
		}
		if (vb && clk > 1000) frame();
	}
	printf("line %.4f kHz, picture %.4f Hz, %.1f lines, blits started while busy %ld, pictures of a wrong size %ld, bytes for layer 1 without bit 2 of port e0 %ld, with a hole %ld, screen turned %ld times\n", 40000.0 / hp, 40e6 / vp, (double)vp / hp, early, badsize, solid, holes, turns);
	if (got.size()) { size_t i = 0; long sum = 0; printf("coins counted for each press:"); for (int g : got) { if (i % 6 == 0) printf(" %.2f s", held[i]); printf(" %d", g); sum += g; i++; } printf("; %zu presses, %ld coins\n", got.size(), sum); }
	if (!o["mame"]) printf("%ld pictures shown, lines of a wrong length %ld, pictures of a wrong length %ld, pauses %ld, picture interrupts %ld, sample interrupts %ld\n", seen, badline, badpic, pauses, irqs, nmis);
	fclose(au); fclose(lg); fclose(ix); fclose(rw);
}
