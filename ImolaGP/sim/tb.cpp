// Runs the board and saves the same things as cap.lua.
// tb rom frames prefix [key=value]
//   mame=1  60 Hz and drawing as in MAME, 2 60 Hz only     first= every=  frames to save in prefix.rec     script=file  lines "frame name value"
//   pauses=n  n pauses at any clock, inputs stand still with the game     hash=1  one line for each picture of the game in prefix.h
//   coins=1/2 presses of 0.02 to 2 s of one coin switch at any clock, with pauses=n pauses begin or end inside them
//   rgb=1   save the monitor picture         wav=1  save the sound (48 kHz, s16)     timing=1  measure the sync     load=1  busy time
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
typedef std::vector<unsigned char> bytes;

int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> opt = {{"first",1},{"every",1},{"mame",0},{"rec",1},{"rgb",0},{"wav",0},{"raw",1},{"panel",1},{"steer",128},{"paddle",128}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); if (!f) { perror(v.c_str()); return 2; } std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	bytes rom(0x6000, 0); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { perror(argv[1]); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() {
		t->i_dsw_a = opt["dswa"]; t->i_dsw_b = opt["dswb"]; t->i_as_mame = opt["mame"] != 0; t->i_mame_night = opt["mame"] == 1; t->i_raw = opt["raw"]; t->i_old_set = opt["old"];
		t->i_buttons = opt["b1"] | opt["b2"] << 1 | opt["b3"] << 2; t->i_coin1 = opt["coin1"]; t->i_coin2 = opt["coin2"]; t->i_pause = opt["pause"];
		t->i_joy = opt["joy"]; t->i_stick_l = opt["stick"]; t->i_stick_r = opt["stickr"]; t->i_paddle = opt["paddle"]; t->i_spinner = opt["spinner"]; t->i_mouse = opt["mouse"]; t->i_direct = opt["direct"];
		t->i_panel_on = opt["panel"]; t->i_flip = opt["flip"]; t->i_h_adj = opt["hadj"] & 15; t->i_v_adj = opt["vadj"] & 15;
	};
	bool want_f = opt["rgb"] || opt["scr"] || opt["timing"], want_s = opt["wav"];
	// build.sh makes every clock work on both edges: one evaluation for each clock
	auto tick = [&]() { bool c = t->c_step, d = t->d_step, cx = t->cx_step, dx = t->dx_step; t->clk ^= 1; t->c_clk ^= c; t->d_clk ^= d; t->cx_clk ^= cx; t->dx_clk ^= dx; t->f_clk ^= want_f; t->s_clk ^= want_s; t->eval(); };
	auto run_script = [&](long fr) { auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) { if (i->second.first == "poke") B(main_ram__DOT__mem)[i->second.second >> 8 & 0x3ff] = i->second.second & 255; else opt[i->second.first] = i->second.second; } apply(); };
	// pilot=1: the driver of pilot.lua, but through the controls of the core (raw=0): left stick, gas and gear buttons
	int target = 0;
	auto pilot = [&](long fr) {
		auto &R = B(main_ram__DOT__mem); auto &V = B(back_ram__DOT__mem);
		opt["coin1"] = fr % 700 >= 300 && fr % 700 < 306; opt["coin2"] = fr % 1400 >= 340 && fr % 1400 < 346;
		int w[9]; for (int i = 0; i < 9; i++) w[i] = R[0x80 + 2 * i] | R[0x81 + 2 * i] << 8;
		long joy = 16 | (R[0xc3] < 26 ? 64 : 128); int stick = 0;
		if (w[0] >= 0xc000) {
			int row = (w[0] - 0xc000) >> 6, col = w[0] & 63;
			if (fr % 4 == 0 || !target) {
				int cnt[256] = {0}, road = 0; for (int y = 60; y <= 200; y += 7) for (int c = 0; c < 64; c += 5) { int b = V[y * 64 + c]; if (++cnt[b] > cnt[road]) road = b; }
				double best = -1e9;
				for (int y = 16; y <= 236; y += 4) {
					int d = 0;
					for (; d < 44; d++) {
						int c = (col - 1 - d) & 63; bool ok = true;
						for (int q = y; q <= y + 15; q += 5) { int b = V[(q & 255) * 64 + c]; if (b != road && (b & 15)) ok = false; }
						for (int i = 1; i < 9; i++) if (w[i] >= 0xc000 && abs(((w[i] - 0xc000) >> 6) - y) < 24 && ((c - w[i]) & 63) < 5) ok = false;
						if (!ok) break;
					}
					double v = d * 6 - abs(y - row) * .5 - abs(y - 120) * .1; if (v > best) { best = v; target = y; }
				}
			}
			int e = target - row; if (abs(e) > 2) { stick = -e * 6; stick = stick > 127 ? 127 : stick < -127 ? -127 : abs(stick) < 14 ? (stick < 0 ? -14 : 14) : stick; }
		}
		opt["joy"] = joy; opt["stick"] = stick & 255; apply();
	};
	run_script(0); t->i_reset = 1; t->i_steer_in = 0;
	for (size_t i = 0; i < rom.size(); i++) { t->i_rom_wr = 1; t->i_rom_addr = i; t->i_rom_data = rom[i]; tick(); }
	t->i_rom_wr = 0; for (int i = 0; i < 100; i++) tick(); t->i_reset = 0; tick();
	const double hz = 48e6;
	FILE *rec = opt["rec"] ? fopen((prefix + ".rec").c_str(), "wb") : nullptr;
	FILE *au = opt["wav"] ? fopen((prefix + ".s16").c_str(), "wb") : nullptr;
	FILE *wl = opt["wlog"] ? fopen((prefix + ".w").c_str(), "wb") : nullptr; long fclk = 0;      // writes into the pictures, as writes.lua
	FILE *sc = opt["scr"] ? fopen((prefix + ".scr").c_str(), "wb") : nullptr;      // every picture of the output, rgb
	double next_au = 0, next_pot = 0.020; int nmi_left = 0;
	bytes img(208 * 240, 0), old = img, scr; long fr = -1, clk = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, w = 0, width = 0, lines = 0, height = 0, hsw = 0, vsw = 0, hfp = 0, lastact = 0, vfp = 0, lastline = 0;
	bool pvb = true, phs = false, pvs = false, phb = true;
	long first = opt["first"], every = opt["every"];
	long maxstep = 0, watch = opt["watch"], hits = 0;
	// pauses and coins, both by the clock and not by the picture
	srand(opt["seed"] + 1); auto rnd = [&](long n) { return (rand() * 32768L + rand()) % n; };
	long pauses = opt["pauses"], pa_next = pauses && !opt["coins"] ? 48000000 + rnd(1000000) : -1, pa_end = -1, pa_done = 0, pa_coin = 0, moved = 0, ces = 0; bool paused = false;
	struct Press { double s; long at, end; int c0, c1; }; std::vector<Press> press; size_t cur = 0; int coin_bad = 0, got = 0, last_cr = 0;      // got: credits given, counted when 207B goes up
	if (opt["coins"]) { long at = 60000000; for (int i = 0; i < 24; i++) { double s = i % 2 == 0 ? 0.02 : i % 4 == 1 ? 0.1 : i % 8 == 3 ? 0.5 : 2.0; at += rnd(3000000); press.push_back({s, at, at + (long)(s * hz), 0, 0}); at += (long)(s * hz) + 40000000; } }
	FILE *hf = opt["hash"] ? fopen((prefix + ".h").c_str(), "w") : nullptr;
	bool was_ce = false; unsigned long long was = 0; auto outs = [&]() { return (unsigned long long)t->rgb | (unsigned long long)t->hblank << 24 | t->vblank << 25 | t->hsync << 26 | t->vsync << 27; };
	const bool pot = opt["raw"], want_rgb = opt["rgb"];
	while (fr < frames) {
		if (B(pix_ce) && B(pix_on) && B(run)) img[B(pix_y) * 208 + B(pix_x)] = B(pix);
		if (pa_next >= 0 && clk >= pa_next && !paused) { paused = true; pa_end = clk + 1 + rnd(5 * 786432); opt["pause"] = 1; t->i_pause = 1; pa_done++; pa_coin += opt["coin1"] || opt["coin2"]; }
		if (paused && clk >= pa_end) { paused = false; opt["pause"] = 0; t->i_pause = 0; pa_next = pa_done < pauses ? clk + rnd(2 * 15 * 786432) : -1; }
		if (cur < press.size()) { Press &p = press[cur]; bool two = opt["coins"] == 2; 
			if (clk == p.at) { p.c0 = got; opt[two ? "coin2" : "coin1"] = 1; apply(); if (pauses) { int k = cur % 3; long l = p.end - p.at; pa_next = k == 0 ? clk : k == 1 ? clk + rnd(l) : clk + l / 2; pauses = 1000; } }
			if (clk == p.end) { opt[two ? "coin2" : "coin1"] = 0; apply(); }
			if (clk == p.end + 36000000) { int d = got - p.c0; if (d != 1) coin_bad++; printf("coin %ld held %.2f s at picture %ld: %d credit%s\n", opt["coins"], p.s, fr, d, d == 1 ? "" : "  WRONG"); fflush(stdout); cur++; if (cur == press.size()) break; } }
		if (B(vb_start) && B(game_on)) {
			fr++; { int b = B(main_ram__DOT__mem)[0x7b], n = (b >> 4) * 10 + (b & 15); if (n > last_cr) got += n - last_cr; last_cr = n; }
			if (hf) { unsigned long long h = 14695981039346656037ull; auto add = [&](const unsigned char *b, size_t n) { for (size_t i = 0; i < n; i++) h = (h ^ b[i]) * 1099511628211ull; };
				add(&B(main_ram__DOT__mem)[0], 1024); add(&B(draw_ram__DOT__mem)[0], 1024); add(&B(back_ram__DOT__mem)[0], 16384); add(&B(cars_ram__DOT__mem)[0], 16384); add(&B(ay_reg)[0], 16); add((unsigned char *)&B(digits)[0], 15); add(img.data(), img.size());
				fprintf(hf, "%ld %016llx\n", fr, h); fflush(hf); }
			if (rec && fr >= first && (fr - first) % every == 0) {
				unsigned char d[30], id[4]; for (int i = 0; i < 30; i++) d[i] = B(digits)[i / 8] >> (i % 8 * 4) & 15;
				memcpy(id, &fr, 4); fwrite(id, 1, 4, rec);
				fwrite(&B(main_ram__DOT__mem)[0], 1, 1024, rec); fwrite(&B(draw_ram__DOT__mem)[0], 1, 1024, rec);
				fwrite(&B(back_ram__DOT__mem)[0], 1, 16384, rec); fwrite(&B(cars_ram__DOT__mem)[0], 1, 16384, rec);
				fwrite(d, 1, 30, rec); fwrite(&B(ay_reg)[14], 1, 2, rec); fwrite((opt["mame"] ? old : img).data(), 1, img.size(), rec);
			}
			old = img;      // MAME hands out the picture one frame later
			if (opt["trace"] && fr > 0 && fr % opt["trace"] == 0) { auto &R = B(main_ram__DOT__mem); int a = R[0x80] | R[0x81] << 8;
				printf("%ld car %d speed %d time %02x score %02x%02x credits %02x sec %02x prog %02x cmd %02x first %02x next %02x extended %02x\n", fr, a >= 0xc000 ? (a - 0xc000) >> 6 : -1, R[0xc3], R[0x40], R[0x43], R[0x44], R[0x42], R[0x95], R[0xef], R[0x92], R[0xf6], R[0x117], R[0xb3]); fflush(stdout); }
			if (opt["pilot"] && fr > 0) pilot(fr);
			if (opt["coinev"] && fr > 0) { long e = opt["coinev"], q = fr % (2 * e); opt["coin1"] = q >= 10 && q < 16; opt["coin2"] = q >= e + 10 && q < e + 16; apply(); }
			if (wl) { struct { unsigned t; unsigned short a; unsigned char v, m; } q = {(unsigned)fr, 0xffff, B(ay_reg)[14], B(mode)}; if (fr > 0) fwrite(&q, 8, 1, wl); fclk = clk; }
			if (fr > 0) run_script(fr);
		}
		if (pot) {                       // MAME's steering timer
			if (clk / hz >= next_pot) {
				int s = opt["steer"] & 255, m = 0;
				if (s & 0x7f) { m = s & 0x7f; if (!(s & 0x80)) { m = (-s) & 0x7f; t->i_steer_in = ((t->i_steer_in << 1) | (~t->i_steer_in >> 1 & 1)) & 15; } nmi_left = 100; next_pot += (long)(6500 + 100000.0 / m) * 1e-6; }
				else next_pot += 0.020;
			}
			t->i_nmi_in = nmi_left > 0; if (nmi_left) nmi_left--;
		}
		if (wl && B(d_wr) && (B(da) >> 14) == 3) { struct { unsigned t; unsigned short a; unsigned char v, m; } q = {(unsigned)(clk - fclk), (unsigned short)(B(da) & 0x3fff), B(ddo), B(mode)}; fwrite(&q, 8, 1, wl); }
		if (watch) { static int pc = 0, was = 0; static std::vector<int> hist;
			int a = B(da); if (!B(d_m1_n) && !B(d_mreq_n) && a != pc) { pc = a; hist.push_back(a); if (hist.size() > 60) hist.erase(hist.begin()); }
			int w = B(d_wr_now); if (w && !was && a >= watch && a < watch + opt["span"]) { printf("fr %ld clk %ld wr %04x=%02x pc", fr, clk, a, B(ddo)); for (int h : hist) printf(" %04x", h); puts(""); if (++hits > 6) return 0; }
			was = w; }
		tick(); clk++;
		if (want_f) { if (was_ce) { ces++; moved += outs() != was; } was_ce = t->ce_pix; was = outs(); }
		if (au && clk / hz >= next_au) { short s = (short)t->audio; fwrite(&s, 2, 1, au); next_au += 1 / 48000.0; }
		if (!want_f || !t->ce_pix) continue;
		if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; hfp = clk - lastact; } if (!t->hsync && phs) hsw = clk - lhs;
		if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; vfp = clk - lastline; } if (!t->vsync && pvs) vsw = clk - lvs;
		if (!t->hblank && !t->vblank) { if (want_rgb || sc) { scr.push_back(t->rgb >> 16); scr.push_back(t->rgb >> 8); scr.push_back(t->rgb); } w++; lastline = clk; }
		if (!t->hblank) lastact = clk;
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			height = lines;
			if (want_rgb && fr >= first && (fr - first) % every == 0) { char nm[600]; snprintf(nm, sizeof nm, "%s_%05ld.ppm", prefix.c_str(), fr); FILE *o = fopen(nm, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, height); fwrite(scr.data(), 1, scr.size(), o); fclose(o); }
			if (sc && fr >= first) fwrite(scr.data(), 1, scr.size(), sc);
			scr.clear(); w = 0; lines = 0;
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	if (opt["pauses"]) printf("pauses %ld, %ld of them began during a coin press\n", pa_done, pa_coin);
	if (opt["coins"]) printf("coin switch %ld: %zu presses, %d wrong\n", opt["coins"], press.size(), coin_bad);
	if (want_f) printf("outputs moved in the clock of ce_pix: %ld of %ld\n", moved, ces);
	if (hf) fclose(hf); if (sc) fclose(sc); if (wl) fclose(wl); if (au) fclose(au); if (rec) fclose(rec);
	if (!want_f) return 0;
	printf("hsync %.3f kHz %.2f us (front %.2f us), vsync %.3f Hz %.1f lines (front %.1f), %ld x %ld\n", hz / 1000 / hp, hsw / hz * 1e6, hfp / hz * 1e6, hz / vp, (double)vsw / hp, (double)vfp / hp, width, height);
	return 0;
}
