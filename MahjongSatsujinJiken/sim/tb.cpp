// Runs the board and writes pictures, sound (s16le, 48 kHz) and port writes in the same form as cap.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dswa key0-key9 jam1 jam2 sys (as the program reads them), joy0 joy1 usejoy ps2 test, tel, mame fast flip pause reset hadj vadj
//         load=1 (through the loading port), raster=1 (pictures from the video output) from=<first frame of these>, lag nmiph irqph (moments for the MAME timing, in clocks), script=<file>
// script lines: "frame name value"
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
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dswa",0x9f},{"jam1",255},{"jam2",255},{"sys",255},{"mame",1},{"irqph",-2}};
	for (int i = 0; i < 10; i++) o["key" + std::to_string(i)] = 255;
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
	auto apply = [&]() { t->dsw = o["dswa"]; t->telephone = o["tel"]; t->sys = o["sys"]; t->jam1 = o["jam1"]; t->jam2 = o["jam2"]; t->p1 = t->p2 = 0;
		for (int i = 0; i < 5; i++) { t->p1 |= (o["key" + std::to_string(i)] & 63) << 6 * i; t->p2 |= (o["key" + std::to_string(i + 5)] & 63) << 6 * i; }
		t->joy_0 = o["joy0"]; t->joy_1 = o["joy1"]; t->ps2_key = o["ps2"]; t->use_joy = o["usejoy"]; t->test = o["test"];
		t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->shorter = o["shorter"] & 3; t->narrow = o["narrow"] & 1; t->pause_in = o["pause"]; t->reset = o["reset"];
		t->as_mame = o["mame"]; t->fast_blit = o["fast"]; t->osd_flip = o["flip"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	while (!t->ram_ready) tick();
	if (o["load"]) for (size_t i = 0; i < rom.size(); i++) {
		t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; do tick(); while (t->rom_wait);
	} else {
		for (int i = 0; i < 65536; i++) { B(main_rom__DOT__mem)[i] = rom[i]; B(voice_rom__DOT__mem)[i] = rom[65536 + i]; B(voice_rom__DOT__mem)[65536 + i] = rom[131072 + i]; }
		for (size_t i = 196608; i < rom.size(); i += 2) r->top__DOT__chip__DOT__mem[(i - 196608) / 2] = rom[i] | rom[i + 1] << 8;
	}
	for (int i = 0; i < 1000; i++) tick();
	apply(); t->reset = 0; if (o.count("lag")) B(busy_lag) = o["lag"];
	if (o.count("nmiph")) B(nmi_div) = (512 - o["nmiph"]) & 511;              // these many clocks later
	if (o.count("irqph")) B(frame) = (2000000 - 3 * o["irqph"]) % 2000000;
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	const int LINES = o["tel"] ? 240 : 224; const size_t PIC = 512 * LINES; f = fopen((p + ".dim").c_str(), "w"); fprintf(f, "%d\n", LINES); fclose(f); std::vector<unsigned> img(PIC), last; std::vector<unsigned> scan;
	std::map<std::string, std::map<long,long>> sy; long want = 0, held = 0, nextp = 0, nextq = 0, npause = 0, nposs = 0, after = 0, front = 999, vb0 = 0; bool pvb = false; long bounces = 0, hpics = 0, hdiff = 0; int ps = 0; std::vector<unsigned> hs, hl; long hx0 = 999, hx1 = -1, hy0 = 999, hy1 = -1, holds = 0; bool hold0 = false; long lines = 0, llv = 0, vw = 0; unsigned seed = o["rpause"] + 7 * o["rpos"] + 1; auto rnd = [&]() { seed = seed * 1103515245u + 12345u; return (long)(seed >> 1 & 0x3fffffff); };
	long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, early = 0, late = 0, badsize = 0; bool phs = 0, pvs = 0; double nexts = 0;
	auto frame = [&]() {
		const bool turn = o["flip"] & 1;
		if (o["raster"] && fr >= o["from"]) { if (scan.size() != PIC) badsize++; img = scan; img.resize(PIC); scan.clear(); }
		else for (int y = 0; y < LINES; y++) for (int x = 0; x < 512; x++) {
			int top = (256 - LINES) / 2, xx = x, yy = y + top;
			if (B(flip) ^ turn) { xx ^= 511; yy ^= 255; }
			yy = (yy + B(scroll)) & 255;
			unsigned w = B(frame_buffer__DOT__mem)[yy << 8 | xx >> 1], c = !B(show) ? 255 : xx & 1 ? w & 255 : w >> 8;
			unsigned R = B(palette_lo__DOT__mem)[c] & 15, G = B(palette_hi__DOT__mem)[c] >> 4, Bl = B(palette_hi__DOT__mem)[c] & 15;
			img[y * 512 + x] = (R << 16 | G << 8 | Bl) * 17;
		}
		if (img != last) { fwrite(img.data(), 4, PIC, rw); last = img; pics++; }
		bool drawing = o["mame"] ? B(blitter__DOT__st) != 0 : B(blit_busy);
		fprintf(ix, "%ld %d\n", pics - 1, drawing); fprintf(lg, "%.3f frame %04lx 00\n", (clk - held) / 40.0, fr); fr++;
		auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second | (i->second.first == "joy0" ? o["joy0"] & 1 << 14 : 0);
		bool joy = false; for (auto i = e.first; i != e.second; ++i) joy |= i->second.first.rfind("joy", 0) == 0;
		apply(); if (joy) r->top__DOT__controls__DOT__msc = 39998;      // the pad is looked at now, not up to 1 ms later
	};
	const long tr0 = o["trace"] * 40, tr1 = tr0 + o["tracelen"] * 40; // microseconds
	while (fr < frames) {
		// rpause: pause and go on at random moments; rpos: random new positions
		if (o["rpause"] && clk >= nextp && fr > 5) {
			auto length = [&]() { return npause == 20 ? 480000000L : (o["pp"] ? 2000000 : 1000) + rnd() % 4000000; };       // the 20th lasts 12 s
			if (!o["pp"]) { t->pause_in = o["pause"] ^= 1; npause += t->pause_in; nextp = clk + (o["pause"] ? length() : 1000 + rnd() % 12000000); }
			else {                               // Pause of the pad, or P of the keyboard: every press stops the game or lets it go on
				static bool down = false, key = false; static int strobe = 0, bn = 0;
				if (bn) { bn--; o["joy0"] ^= 1 << 14; t->joy_0 = o["joy0"]; nextp = clk + 2000 + rnd() % 40000; bounces++; if (!bn) nextp = after; goto done; }
				down = !down; if (down) key = !key && !o["ps2busy"];
				if (key) { strobe ^= 1; t->ps2_key = o["ps2"] = strobe << 10 | down << 9 | 0x4d; } else { o["joy0"] = (o["joy0"] & ~(1L << 14)) | (long)down << 14; t->joy_0 = o["joy0"]; if (o["bounce"]) bn = 6; }
				if (down) { want ^= 1; npause += want; }
				nextp = clk + (down ? 200000 + rnd() % 2000000 : want ? length() : 2000000 + rnd() % 12000000);
				if (bn) { after = nextp + 300000; nextp = clk + 3000; }
				done:;
			}
		}
		// pauseat, pauselen: one press of Pause on the pad at this picture, one more so many ms later
		if (o["pauseat"] && fr >= o["pauseat"] && ps < 4) { if (!ps && !nextp) nextp = clk; if (clk >= nextp) { static const int up = 2000000; o["joy0"] ^= 1 << 14; t->joy_0 = o["joy0"]; nextp = clk + (ps == 1 ? o["pauselen"] * 40000 : up); ps++; npause += ps == 1; } }
		if (o["rpos"] && clk >= nextq) { long q = nposs < 256 ? nposs : rnd() & 255; nposs++; o["shorter"] = rnd() % 3; t->shorter = o["shorter"]; if (o["rnarrow"]) { o["narrow"] = rnd() & 1; t->narrow = o["narrow"]; } o["hadj"] = q & 15; o["vadj"] = q >> 4; t->h_adj = q & 15; t->v_adj = q >> 4; nextq = clk + 700000 + rnd() % 1400000; }
		const bool raster = o["raster"] && fr >= o["from"] - 1, leap = !raster && !(o.count("leap") && !o["leap"]);
		if (B(out)) { unsigned a = B(a) & 255; fprintf(lg, "%.3f out %02x %02x\n", (clk - held) / 40.0, a, B(dout)); if (B(blit_wr) && (a & 7) == 5 && B(blit_busy)) early++; }
		// four clocks in one when nothing goes on between the clock enables
		int st = B(blitter__DOT__st);
		t->leap = leap && !(B(div) & 3) && (st == 0 || (st == 2 && !B(blitter__DOT__due))) && B(hold) == r->top__DOT__pause && !t->shorter && !o["rpos"] && !B(active) && !B(cpu_want) && B(prot_rd) == B(prot_old);
		if (!B(prot_rd) && B(prot_old) && (B(cpu_want) || (B(active) && B(owner)))) late++;
		if (tr0 && clk >= tr0 && clk < tr1) { static unsigned ls = ~0u; unsigned s = B(a) | B(m1_n) << 16 | B(mreq_n) << 17 | B(iorq_n) << 18 | B(rd_n) << 19 | (B(nmi) != 0) << 20 | B(irq) << 21;
			if (s != ls) fprintf(stderr, "%.3f a %04x%s%s%s%s%s%s cnt %x\n", clk / 40.0, B(a), B(m1_n) ? "" : " M1", B(mreq_n) ? "" : " MREQ", B(iorq_n) ? "" : " IORQ", B(rd_n) ? "" : " RD", B(nmi) ? " nmi" : "", B(irq) ? " irq" : "", B(nmi_cnt)); ls = s; }
		t->clk = 0; t->eval(); const bool hb = t->hblank, vbl = t->vblank; const unsigned px = t->rgb; // as arcade_video sees them, before the edge
		bool vb = B(irq_tick) && !B(hold), ce = t->ce_pix;
		const long c0 = clk; { long d = t->leap ? 4 : 1; clk += d; if (B(hold)) held += d; } t->clk = 1; t->eval();
		if (clk >= nexts) { short x = (short)t->audio; fwrite(&x, 2, 1, au); nexts += 40e6 / 48e3; }
		if (ce) {
			if (t->hsync && !phs) { hp = c0 - lhs; if (lhs) sy["line, clocks"][hp]++; lhs = c0; lines++; if (t->vsync) vw++; }
			if (!t->hsync && phs) sy["hsync, clocks"][c0 - lhs]++;
			if (t->vsync && !pvs) { vp = c0 - lvs; if (lvs) sy["picture, lines"][lines - llv]++; lvs = c0; llv = lines; vw = 1; }
			if (!t->vsync && pvs) sy["vsync, lines"][lines - llv]++;
			if (vbl && !pvb) vb0 = lines; if (t->vsync && !pvs) front = std::min(front, lines - vb0); pvb = vbl;
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) sy["sync dots in the picture"][1]++;
			phs = t->hsync; pvs = t->vsync;
			if (raster && B(hold)) {        // pictures while the game stands still: all the same?
				if (!hold0) { hs.clear(); hl.clear(); holds++; } hold0 = true;
				if (!hb && !vbl) hs.push_back(px & 0xfff);
				if (hs.size() == PIC) { hpics++; if (!hl.empty() && hs != hl) { hdiff++; for (size_t i = 0; i < PIC; i++) if (hs[i] != hl[i]) { long x = i % 512, y = i / 512; hx0 = std::min(hx0, x); hx1 = std::max(hx1, x); hy0 = std::min(hy0, y); hy1 = std::max(hy1, y); } }
					hl = hs; hs.clear(); }
			} else hold0 = false;
			if (raster && !B(hold) && !hb && !vbl) scan.push_back(((px >> 8 & 15) << 16 | (px >> 4 & 15) << 8 | (px & 15)) * 17);
		}
		if (vb) frame();
	}
	printf("line %.4f kHz, picture %.4f Hz, %.1f lines, blits started while busy %ld, protection reads too late %ld, pictures of a wrong size %ld\n", 40000.0 / hp, 40e6 / vp, (double)vp / hp, early, late, badsize);
	for (auto &a : sy) { printf("%s:", a.first.c_str()); for (auto &b : a.second) printf(" %ld x%ld", b.first, b.second); printf("\n"); }
	printf("lines from the end of the picture to the vsync, least %ld\n", front);
	if (hpics) printf("pictures while the game stood still %ld in %ld pauses, unlike the one before %ld (dots %ld-%ld, lines %ld-%ld)\n", hpics, holds, hdiff, hx0, hx1, hy0, hy1);
	if (o["bounce"]) printf("extra contacts of the button %ld\n", bounces);
	if (o["pp"]) printf("Pause at the end: %d, wanted %ld\n", (int)r->top__DOT__controls__DOT__stopped, want);
	printf("pauses %ld, positions %ld, time %.1f s\n", npause, nposs, clk / 40e6);
	fclose(au); fclose(lg); fclose(ix); fclose(rw);
}
