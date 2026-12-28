// Runs the game and writes pictures, sound (s16le, 48 kHz), memory and register writes
// in the same form as mame.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 p1 p2 sys coin, joy joy1 usejoy (MiSTer controls), flip hadj vadj pause, every=n, script=<file>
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
#ifdef SIM24
#define MEM r->top__DOT__mem
#define BAD 0
const int MHZ = 24;       // half the clocks, no memory chip
#else
#define MEM r->top__DOT__chip__DOT__mem
#define BAD r->top__DOT__chip__DOT__bad
const int MHZ = 48;
#endif
#define G(x) r->top__DOT__game__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw1",0xbf},{"dsw2",0xbe},{"p1",0xff},{"p2",0xff},{"sys",0xff},{"coin",0},{"lead",MHZ * 2 / 3},{"every",1},{"seed",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xe6800, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	if (o["secs"]) { signal(SIGALRM, [](int) { exit(3); }); alarm(o["secs"]); }   // stop early, for profiling
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"]; t->coin = o["coin"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->flip = o["flip"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; };
	uint64_t z = o["seed"] * 0x9E3779B97F4A7C15ull | 1; auto rn = [&](uint32_t n) { z ^= z << 13; z ^= z >> 7; z ^= z << 17; return (long)((uint32_t)(z >> 20) % n); };
	long reads = 0, wrong = 0; bool rlat = o["rlat"];
#ifndef SIM24
	// rlat=1: the memory chip is busy at random, half of the clocks and now and then up to 60 clocks together, and refreshes at random moments
	int run = 0; std::vector<unsigned> asked;
	auto tick = [&]() {
		if (rlat) { if (run) run--; else if (rn(300) == 0) run = rn(60); r->top__DOT__loader__DOT__sdram__DOT__busy = run || rn(2); r->top__DOT__loader__DOT__sdram__DOT__more_rfsh = rn(200) == 0; }
		if (t->m_ok) { if (asked.empty()) { wrong++; } else { unsigned a = (asked[0] >> 1) * 4; asked.erase(asked.begin()); reads++;
			unsigned w = rom[a] | rom[a + 1] << 8 | rom[a + 2] << 16 | (unsigned)rom[a + 3] << 24; if (w != t->m_q && wrong++ < 5) printf("wrong word pair at %05x\n", a); } }
		if (t->m_ack) asked.push_back(t->m_addr);
		t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
#else
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
#endif
	apply(); t->reset = 1; t->init = 0;
	while (!t->ready) tick();
	// load=1: through the loader and the memory chip, as on MiSTer; otherwise the chip is filled at once
	size_t first = 0;
	if (!o["load"]) { first = 0xC0000; for (size_t i = 0; i < first; i += 2) MEM[i / 2] = rom[i] | rom[i + 1] << 8;
		for (size_t i = 3; i < 0x80000; i += 4) G(walls__DOT__mem)[i / 4] = rom[i]; }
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
		*rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb");
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0; bool swr = 0, phs = 0, pvs = 0;
	long wk0 = o["wk0"], wk1 = o["wk1"];      // all writes of the pictures wk0 to wk1
	bool pre = o["pre"]; reads = wrong = 0; G(video__DOT__late) = 0; G(video__DOT__most) = 0;
	// rpause=n: n pauses at random moments, 1 clock to 3 pictures long. Time, pictures and inputs count only while the game runs, so all files must stay the same.
	// rrst=n: n resets at random moments, 1 clock to 1 ms long; a line "reset" in the log
	long pauses = o["rpause"], given = 0, held = 0, nextp = pauses ? rn(MHZ * 1000000) : -1, wall = 0, rsts = o["rrst"], nextr = rsts ? rn(MHZ * 300000) : -1, rend = -1; bool pend = false;
	while (fr < frames) {
		wall++;
		if (nextp >= 0 && wall >= nextp) { pend = !pend; if (pend) given++; nextp = wall + (pend ? 1 + rn(rn(3) ? MHZ * 50000 : 100) : rn(frames / pauses * 2 * MHZ * 16000)); if (!pend && given == pauses) nextp = -1; }
		if (o["rpause"]) t->pause = pend;
		if (nextr >= 0 && wall >= nextr) { t->reset = 1; rend = wall + 1 + rn(rn(2) ? 40 : MHZ * 1000); nextr = -1; }
		if (rend >= 0 && wall >= rend) { t->reset = 0; rend = -1; fprintf(lg, "%ld reset 0000 00\n", clk / (MHZ / 8)); if (--rsts > 0) nextr = wall + rn(rn(3) ? MHZ * 300000 : MHZ * 2000); }
		bool hlt = t->g_halt;
		// pre=1: the picture as it stands just before the pixel clock, as the scaler and the video output of MiSTer take it
		struct { bool hs, vs, hb, vb; unsigned c; } px = {(bool)t->hsync, (bool)t->vsync, (bool)t->hblank, (bool)t->vblank, t->rgb};
		bool ce = t->ce_pix, le = ce && t->g_line_end; int v = t->g_v;
		tick(); if (!hlt) clk++;
		long T = clk / (MHZ / 8);
		if (hlt) { if (ce) { phs = t->hsync; pvs = t->vsync; lhs = lvs = 0; } if (le && v == 239) { held++; img.clear(); } if (t->g_halt) continue; }
		if (t->g_wr) { unsigned a = t->g_a & ~1u, d = (t->g_be & 1 ? t->g_dout & 0xff : 0) | (t->g_be & 2 ? t->g_dout & 0xff00 : 0);
			const char *k = a >= 0xd800 && a < 0xd810 ? "reg" : a >= 0xd000 && a < 0xd008 ? "cmd" : a >= 0xd200 && a < 0xd300 ? "shm" : (a < 0x4000 || (a >> 12) == 12) && fr >= wk0 && fr < wk1 ? "wk" : 0;
			if (k && k[0] == 'w') { for (int i = 0; i < 2; i++) if (t->g_be >> i & 1) fprintf(lg, "%ld wk %04x %02x\n", T, a + i, t->g_dout >> 8 * i & 0xff); }
			else if (k) fprintf(lg, "%ld %s %04x %02x\n", T, k, a, d); }
		if (hlt) continue;      // goes on: a write that waited is noted, the rest was before the pause
		if (t->s_iw && (t->s_a & 0xfe) == 0) fprintf(lg, "%ld ym %04x %02x\n", T, t->s_a & 1, t->s_dout);
		if (t->s_wr && !swr && (t->s_a >> 14) == 1) fprintf(lg, "%ld shs %04x %02x\n", T, t->s_a, t->s_dout);
		swr = t->s_wr;
		if (clk % (MHZ * 1000 / 48) == 0) { short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (!pre) px = {(bool)t->hsync, (bool)t->vsync, (bool)t->hblank, (bool)t->vblank, t->rgb};
		if (ce) {
			if (px.hs && !phs) { if (lhs) hp = clk - lhs; lhs = clk; }
			if (px.vs && !pvs) { if (lvs) vp = clk - lvs; lvs = clk; }
			phs = px.hs; pvs = px.vs;
			if (!px.hb && !px.vb) { img.push_back(px.c); img.push_back(px.c >> 8); img.push_back(px.c >> 16); img.push_back(0); }
		}
		if (le && v == 239) {
#ifdef MAME_RULES
			for (int i = 0; i < 2048; i++) G(video__DOT__txt_s)[i] = G(video__DOT__txt0__DOT__mem)[i] | G(video__DOT__txt1__DOT__mem)[i] << 8;
#endif
			if (fr && img.size() != 256 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
			img.resize(256 * 224 * 4);
			if (fr % o["every"] == 0 && img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %04lx 00\n", T, fr);
			auto both = [&](auto &lo, auto &hi, int words) { std::vector<unsigned char> m; for (int i = 0; i < words; i++) { m.push_back(lo[i]); m.push_back(hi[i]); } fwrite(m.data(), 1, m.size(), rm); };
			both(G(ram0__DOT__mem), G(ram1__DOT__mem), 0x2000); both(G(video__DOT__txt0__DOT__mem), G(video__DOT__txt1__DOT__mem), 0x800);
			fr++;
			if (fr % 30 == 0) for (FILE *q : {au, lg, ix, rw, rm}) fflush(q);
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) { o[i->second.first] = i->second.second;
				if (i->second.first[0] == 'w' && i->second.first.size() == 5) { int w = strtol(i->second.first.c_str() + 1, 0, 16) / 2; G(ram0__DOT__mem)[w] = i->second.second; G(ram1__DOT__mem)[w] = i->second.second >> 8; } }     // w1874 n: a word into the memory
			apply();
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %ld lines, memory chip errors %d, late lines %d\n", MHZ * 1e3 / hp, MHZ * 1e6 / vp, vp / hp, BAD, G(video__DOT__late));
	printf("reads of the memory chip %ld, wrong %ld; longest line work %d of %d clocks; pauses %ld, pictures held %ld\n", reads, wrong, G(video__DOT__most), MHZ == 48 ? 3136 : 1568, given, held);
	for (FILE *q : {au, lg, ix, rw, rm}) fclose(q);
}
