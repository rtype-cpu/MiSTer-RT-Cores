// Runs the game and writes pictures, sound (s16le, 48 kHz), memory and register writes
// in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   pauses=n: n pauses of random length at random moments; the logs then count only the time the game runs
//   coins=n: from frame 200 each coin button and Service held 0.02, 0.1, 0.5 and 2 s; prints the credits (n = 1 or 2: half of them)
//   keys: dsw1 dsw2 p1 p2 sys coin, joy joy1 usejoy (MiSTer controls), flip hadj vadj pause, every=n, script=<file>
// OUT.st: per frame, at line 16: scroll positions (4 x 16 bit), control, sprite buffer, text, colours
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
#include <csignal>
#include <unistd.h>
#define G(x) r->top__DOT__game__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw1",0xff},{"dsw2",0xff},{"p1",0xff},{"p2",0xff},{"sys",0xff},{"coin",0xfc},{"lead",32},{"every",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x114400, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	if (o["secs"]) { signal(SIGALRM, [](int) { exit(3); }); alarm(o["secs"]); }   // stop early, for profiling
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"]; t->coin = o["coin"];
		if (!o["coins"]) { t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; } t->use_joy = o["usejoy"]; t->flip = o["flip"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; if (!o["pauses"]) t->pause = o["pause"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1; t->init = 0;
	while (!t->ready) tick();
	// load=1: through the loader and the memory chip, as on MiSTer; otherwise the chip is filled at once
	size_t first = 0;
	if (!o["load"]) { first = 0xD0000; for (size_t i = 0; i < first; i += 2) r->top__DOT__chip__DOT__mem[i / 2] = rom[i] | rom[i + 1] << 8; }
	t->rom_wr = 1; t->rom_addr = first; t->eval();
	for (size_t i = first; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); if (first) continue; t->rom_wr = 0; tick(); while (t->rom_wait) tick(); }
	t->rom_wr = 0;
	// MAME starts at line 240. T80 needs some clocks to come out of the reset, so it is let go "lead" clocks before.
	auto at240 = [&]() { return t->ce_pix && t->g_line_end && t->g_v == 239; };
	while (!at240()) tick();
	tick(); long len = 1; while (!at240()) { tick(); len++; }
	for (long i = 0; i < len + 1 - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i < o["lead"]; i++) tick();
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"),
		*rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb"), *st = fopen((p + ".st").c_str(), "wb");
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0; bool phs = 0, pvs = 0;
	long real = 0, moved = 0, np = o["pauses"], pleft = np, until = 0, held = 0, seed = 12345 + np; bool on = 0; long last5 = -1, cstep = -1, cnext = 0, before = 0;
	auto rnd = [&](long n) { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return (seed >> 8) % n; };
	auto out5 = [&]() { return (long)t->rgb | (long)t->hblank << 24 | (long)t->vblank << 25 | (long)t->hsync << 26 | (long)t->vsync << 27; };
	const int joys[3][2] = {{0x100, 0}, {0x200, 0}, {0x400, 0}}, joys2[3][2] = {{0, 0x100}, {0, 0x200}, {0, 0x400}}; const double secs[4] = {0.02, 0.1, 0.5, 2.0};
	if (np) until = 48000000L * 3 + rnd(4000000);
	while (fr < frames) {
		bool ce = t->ce_pix, le = ce && t->g_line_end, hd = t->held; int v = t->g_v;
		if (ce && last5 >= 0 && out5() != last5) moved++;          // the outputs must not change between two ce_pix
		if (np && real == until) {
			if (!on && pleft) { on = 1; t->pause = 1; pleft--; until = real + 1 + rnd(12000000); }
			else if (on) { on = 0; t->pause = 0; until = real + 1 + rnd(9600000); }
		}
		if (o["coins"] && fr >= 200 && real >= cnext && cstep < 24) {
			int credits = G(ram__DOT__mem)[0x356]; cstep++;
			auto &J = o["coins"] == 1 ? joys : joys2;
			if (cstep % 2 == 1) { t->joy_0 = t->joy_1 = 0; cnext = real + 24000000; }
			else {
				if (cstep) printf("button %d of pad %ld held %.2f s: credits %ld to %d\n", (cstep - 2) / 8 + 1, o["coins"], secs[(cstep - 2) / 2 % 4], before, credits);
				before = credits;
				if (cstep < 24) { t->joy_0 = J[cstep / 8][0]; t->joy_1 = J[cstep / 8][1]; cnext = real + (long)(secs[cstep / 2 % 4] * 48e6); }
			}
		}
		tick(); real++; if (hd) held++; else clk++;
		if (ce) last5 = out5();
		long T = clk / 8;
		if (t->g_wr) { unsigned a = t->g_a;
			if (a >= 0xdc00 && a < 0xdc20) fprintf(lg, "%ld reg %04x %02x\n", T, a, t->g_dout);
			if (a >= 0xd000 && a < 0xdb00 && v >= 15 && v < 240) fprintf(lg, "%ld vis %04x %02x\n", T, a, t->g_dout);     // while the picture is shown
			if (a >= 0xde00 && a < 0xde07) fprintf(lg, "%ld cmd %04x %02x\n", T, a, t->g_dout); }
		if (t->s_wr) { unsigned a = t->s_a;
			const char *k = a == 0x4008 || a == 0x4009 ? "ym" : a == 0x4018 || a == 0x4019 ? "ans" : a == 0x401b ? "cnt" : 0;
			if (k) fprintf(lg, "%ld %s %04x %02x\n", T, k, a, t->s_dout); }
		if (!hd && clk % 1000 == 0) { short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (ce) {
			if (t->hsync && !phs) { hp = real - lhs; lhs = real; }
			if (t->vsync && !pvs) { vp = real - lvs; lvs = real; }
			phs = t->hsync; pvs = t->vsync;
			if (!t->hblank && !t->vblank) { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); }
		}
		if (le && v == 15 && !hd) {
			short s[4] = {(short)t->g_bg_x, (short)t->g_bg_y, (short)t->g_fg_x, (short)t->g_fg_y}; char c = t->g_ctrl;
			fwrite(s, 2, 4, st); fwrite(&c, 1, 1, st); fwrite(&G(video__DOT__buffer__DOT__mem)[0], 4, 128, st);
			fwrite(&G(video__DOT__txtram__DOT__mem)[0], 1, 2048, st); fwrite(&G(video__DOT__palram__DOT__mem)[0], 1, 256, st); fwrite(&G(video__DOT__extram__DOT__mem)[0], 1, 256, st);
		}
		if (le && v == 239 && hd) img.clear();
		if (le && v == 239 && !hd) {
			if (fr && img.size() != 256 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
			img.resize(256 * 224 * 4);
			if (fr % o["every"] == 0 && img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %04lx 00\n", T, fr);
			static const char none[16] = {0};
			fwrite(&G(video__DOT__txtram__DOT__mem)[0], 1, 2048, rm); fwrite(&G(video__DOT__palram__DOT__mem)[0], 1, 256, rm); fwrite(&G(video__DOT__extram__DOT__mem)[0], 1, 256, rm);
			fwrite(none, 1, 16, rm); fwrite(&G(ram__DOT__mem)[0], 1, 0x1e00, rm); fwrite(&G(video__DOT__objram__DOT__mem)[0], 1, 512, rm);
			fr++;
			if (fr % 30 == 0) for (FILE *q : {au, lg, ix, rw, rm, st}) fflush(q);
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %ld lines, memory chip errors %d\n", 48000.0 / hp, 48e6 / vp, vp / hp, r->top__DOT__chip__DOT__bad);
	printf("outputs changed between two ce_pix: %ld times; pauses %ld, %.1f s held of %.1f s\n", moved, np - pleft, held / 48e6, real / 48e6);
	for (FILE *q : {au, lg, ix, rw, rm, st}) fclose(q);
}
