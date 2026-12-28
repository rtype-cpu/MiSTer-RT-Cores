// Runs the board and writes pictures, memory, register writes and sound (s16le, 48 kHz) in the form of cap.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: p1 p2 sys dsw1 dsw2 (as the program reads them), usejoy joy0 joy1, lasso flip pause reset hadj vadj, mame=0 (the picture rate of the core, not that of MAME), script=<file> "frame name value", quiet=1 (no files but the text),
//         pre=1 (picture and blanking are read just before the clock edge at which ce_pix is high, as the circuits behind the core do; without it just after)
//         still=1 (with fast=1: every picture is drawn from the memory as it stands at the end of the game's picture, as MAME does)
//         fast=1 (only processors and memory: no picture, no sound; clocks without an event are left out)
#include "Vtop.h"
#include "Vtop___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"sys", 0x30}, {"dsw1", 0x01}, {"dsw2", 0x0a}, {"mame", 1}};
	std::multimap<long, std::pair<std::string, long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val; if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom; FILE *f = fopen(argv[1], "rb"); if (!f) { fprintf(stderr, "rom\n"); return 2; }
	for (int c; (c = fgetc(f)) != EOF;) rom.push_back(c); fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() {
		t->p1 = o["p1"] & 63; t->p2 = o["p2"] & 63; long s = o["sys"]; t->coin = (~s >> 5 & 1) | (~s >> 4 & 1) << 1; t->start = (s >> 7 & 1) | (s >> 6 & 1) << 1;
		t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"] & 15; t->use_joy = o["usejoy"]; t->joy_0 = o["joy0"]; t->joy_1 = o["joy1"]; t->lasso = o["lasso"]; t->flip = o["flip"];
		t->pause = o["pause"]; t->reset = o["reset"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; };
	int hold = 0, ay = 0, sn = 0; bool rst = 0;
	auto tick = [&]() {
		if (t->reset != rst) { rst = t->reset; hold = 40; }
		bool all = hold > 0; if (all) hold--;                        // around a change of the reset everything runs
		bool ce = B(ce_cpu), ls = t->lasso, go = all || !rst;
		ay = B(ce_ay) || B(z_out) ? 3 : ay ? ay - 1 : 0; sn = B(ce_sn16) || B(sn_wr) ? 9 : sn ? sn - 1 : 0;
		t->g_main = all || (ce && go); t->g_side = all || (ce && ls && go); t->g_z80 = all || ((B(cen_p) || B(cen_n)) && !ls && go);
		t->g_ay = all || (ay && !ls && go); t->g_sn = all || (sn && ls && go);
		t->clk = 1; t->eval(); t->clk = 0; t->g_main = t->g_side = t->g_z80 = t->g_ay = t->g_sn = 0; t->eval(); };
	apply(); t->reset = 1; t->clk = 0; t->eval(); for (int i = 0; i < 60; i++) tick();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	while (!B(vbl_tick)) tick();                  // MAME starts with the blanking
	apply(); tick();
	const bool files = !o["quiet"];
	auto open = [&](const char *e, const char *m) { return files ? fopen((p + e).c_str(), m) : fopen("/dev/null", m); };
	FILE *rw = open(".raw", "wb"), *ix = open(".idx", "w"), *ra = open(".ram", "wb"), *lg = open(".log", "w"), *au = open(".s16", "wb");
	const size_t PIC = 256 * 224; std::vector<unsigned> scan, last; scan.reserve(PIC + 1);
	long fr = 0, pics = 0, badsize = 0, late = 0; long long clk = 0, lhs = 0, lvs = 0; double nexts = 0; bool phs = 0, pvs = 0;
	std::map<long, long> lines, picts, hw, vw;    // lengths seen, and how often
	// MAME: 750000 / 59 cycles of 64 clocks, or 705562 / 61 of 68
	const double period = !o["mame"] ? (o["fast"] ? (o["lasso"] ? 783360 : 811008) : 0) : o["lasso"] ? 68 * 705562.0 / 61 : 64 * 750000.0 / 59; const long own = o["lasso"] ? 783360 : 811008;
	long long due = 0; long extra = 0, seen = 0; const bool still = o["still"], pre = o["pre"]; FILE *sw = open(".seen", "w");   // writes to the picture's memory while it is on its way
	bool fast = o["fast"]; const bool ls = o["lasso"]; int calm = 0; const int cpu_end = ls ? 67 : 63; long long next = (long long)period;
	while (fr < frames) {
		if (fast) {
			// the beam stands still; at the right moment it is put to the last dot before the blanking
			t->hold = 1;
			if (clk == next - 1) { B(timing__DOT__v) = 239; B(timing__DOT__h) = 511; B(timing__DOT__sub) = 15; t->hold = 0; t->eval(); next = (long long)((fr + 2) * period); }
			bool ev = B(ce_cpu) || (!ls && (B(cen_p) || B(cen_n))) || B(vbl_tick) || t->reset; calm = ev ? 0 : calm + 1;
			if (B(paused)) { long k = next - 3 - clk; if (calm >= 4 && k > 0) clk += k; }
			else if (calm >= 2) {
				long k = cpu_end - B(cpu_div) - 1; k = std::min<long long>(k, next - 3 - clk);
				if (!ls) k = std::min<long>(k, 7 - (B(z80_div) + 7) % 8 - 1);
				if (ls && (B(sn_wait)[0] || B(sn_wait)[1])) k = std::min<long>(k, 16 - B(sn_div) - 1);
				if (k > 0) {
					B(cpu_div) += k; B(z80_div) = (B(z80_div) + k) & 31; int pos = (B(sn_div16) * 17 + B(sn_div) + k) % 272; B(sn_div16) = pos / 17; B(sn_div) = pos % 17;
					clk += k;
				}
			}
		}
		else if (period > 0 && clk == due + 1000) extra = (long long)((fr + 1) * period) - due - own;
		if (!fast) { t->hold = extra > 0; if (extra > 0) extra--; }
		if (B(wr) && B(a) >= 0x1800 && B(a) < 0x1804) fprintf(lg, "%ld main %02x %02x\n", fr, B(a) & 3, B(dout));
		if (B(z_out)) fprintf(lg, "%ld snd %02x %02x\n", fr, B(za) & 255, B(zdout));
		if (B(swe) && B(ce_cpu) && B(sa) >> 2 == 0x2c00) fprintf(lg, "%ld snd %02x %02x\n", fr, B(sa) & 3, B(sdout));
		bool vb = B(vbl_tick), ce = t->ce_pix; if (vb && B(sprites__DOT__st) != 7) late++;
		if (still && vb) t->pause = 1;
		if (B(wr) && B(timing__DOT__v) >= 15 && B(timing__DOT__v) < 240) { int x = B(a); if ((x >= 0x400 && x < 0xc00) || (ls ? x >= 0xc00 && x < 0xc80 : x >= 0x1000 && x < 0x1100) || x == 0x1801 || x == 0x1802) seen++; }
		if (ls && B(bwe) && B(ce_cpu) && B(ba) >> 13 == 1 && B(timing__DOT__v) >= 15 && B(timing__DOT__v) < 240) seen++;
		bool on = !t->hblank && !t->vblank; unsigned c = t->rgb;
		tick(); clk++;
		if (still && vb) {
			t->pause = 0; t->hold = 0; scan.clear(); B(timing__DOT__v) = 12;
			for (;;) {
				bool ce2 = t->ce_pix, v2 = B(vbl_tick), on = !t->hblank && !t->vblank; unsigned c = t->rgb; tick();
				if (!pre) { on = !t->hblank && !t->vblank; c = t->rgb; }
				if (ce2 && on) scan.push_back(c);
				if (v2) break;
			}
			if (scan.size() != PIC) badsize++;
			nexts = clk;
		}
		if (!fast && clk >= nexts) { short x = (short)t->audio; fwrite(&x, 2, 1, au); nexts += 1000; }
		if (ce && !fast) {
			if (t->hsync && !phs) { if (lhs) lines[clk - lhs]++; lhs = clk; }
			if (!t->hsync && phs && lhs) hw[clk - lhs]++;
			if (t->vsync && !pvs) { if (lvs) picts[clk - lvs]++; lvs = clk; }
			if (!t->vsync && pvs && lvs) vw[clk - lvs]++;
			phs = t->hsync; pvs = t->vsync;
			if (!pre) { on = !t->hblank && !t->vblank; c = t->rgb; }
			if (on) scan.push_back(c);
		}
		if (vb) {
			if (scan.size() != PIC && !fast && !still) badsize++;
			fprintf(sw, "%ld\n", seen); seen = 0;
			scan.resize(PIC);
			if (scan != last) { fwrite(scan.data(), 4, PIC, rw); last = scan; pics++; }
			fprintf(ix, "%ld\n", pics - 1); scan.clear();
			unsigned char m[0x1800] = {0};
			for (int i = 0; i < 0x400; i++) { m[i] = B(ram__DOT__mem)[i]; m[0x400 + i] = B(vram__DOT__mem)[i]; m[0x800 + i] = B(cram__DOT__mem)[i]; }
			for (int i = 0; i < 256; i++) if (!o["lasso"] || i < 128) m[(o["lasso"] ? 0xc00 : 0x1000) + i] = B(sprite_ram__DOT__mem)[i];
			if (o["lasso"]) for (int i = 0; i < 0x800; i++) m[0x1000 + i] = B(shared__DOT__mem)[i];
			fwrite(m, 1, 0x1800, ra);
			fr++; due = clk; if (fast && fr == o["fastto"]) { fast = false; t->hold = 0; }   // from here on with pictures
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
	}
	auto show = [](const char *n, std::map<long, long> &m) { printf("%s", n); for (auto &x : m) printf(" %ld clocks x%ld", x.first, x.second); printf("; "); };
	if (lines.size() && picts.size()) printf("%.4f kHz, %.4f Hz; ", 48e3 / lines.rbegin()->first, 48e6 / picts.rbegin()->first);
	show("line", lines); show("hsync", hw); show("picture", picts); show("vsync", vw);
	printf("pictures of a wrong size %ld, sprites not ready %ld\n", badsize, late);
	fclose(rw); fclose(ix); fclose(ra); fclose(lg); fclose(au); fclose(sw);
}
