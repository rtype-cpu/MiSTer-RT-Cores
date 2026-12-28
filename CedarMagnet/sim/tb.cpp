// Runs the board and writes pictures, sound (s16le, 50 kHz) and port writes.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: p1 p2 (pressed bits) coin1 coin2 test pause slow speed turn hadj vadj, script=<file> with "frame key value"
//   joy=1 one=0/1 j0 j1: the inputs go through controls.sv (MiSTer buttons), setup=1: held test button
//   ios=1 logs the main and sound ports, win=1 what the main board writes into the others, subs=1 the ports of the other boards, ram=<frame> saves the memories
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <algorithm>
#include <fstream>
#include <sstream>
#define T(x) r->top__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"slow", 1}, {"ram", -1}};
	std::multimap<long, std::pair<std::string, long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xF2000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->t_p1 = ~o["p1"]; t->t_p2 = ~o["p2"]; t->t_coin1 = o["coin1"]; t->t_coin2 = o["coin2"]; t->t_test = o["test"];
		t->joy_on = o["joy"]; t->one_stick = o["one"]; t->joy_0 = o["j0"]; t->joy_1 = o["j1"]; t->setup = 0;
		t->pause = o["pause"]; t->slow_video = o["slow"]; t->shorter = o["short"] & 3; t->real_speed = o["speed"]; t->turn = o["turn"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; };
	// watched from the first clock on, also while the disk is loaded: length of every picture
	long all = 0, avs = 0, apmin = 1L << 40, apmax = 0, apn = 0, load_n = 0; bool aold = false;
	auto tick = [&]() {
#ifdef CHIP
		t->clk = 1; t->clk_ram = 1; t->eval(); t->clk_ram = 0; t->eval(); t->clk = 0; t->clk_ram = 1; t->eval(); t->clk_ram = 0; t->eval();
#else
		t->clk = 1; t->eval(); t->clk = 0; t->eval();
#endif
		all++; if (t->vsync && !aold) { if (apn > 0) { apmin = std::min(apmin, all - avs); apmax = std::max(apmax, all - avs); } apn++; avs = all; } aold = t->vsync;
	};
	apply(); t->reset = 1; for (int i = 0; i < 20; i++) tick();
	for (size_t i = 0; i < rom.size();) { if (!t->dl_wait) { t->dl_wr = 1; t->dl_addr = i; t->dl_data = rom[i]; i++; tick(); t->dl_wr = 0; } tick(); }
	while (!t->ram_ready) tick();
	// nvin=1: saved sectors from <out>.nvin, the way MiSTer sends them; at the end they go to <out>.nv
	if (o["nvin"]) { FILE *n = fopen((p + ".nvin").c_str(), "rb"); if (!n) return 2; int c; for (int i = 0; (c = fgetc(n)) != EOF; i++) { while (t->dl_wait) tick(); t->nv_wr = 1; t->nv_addr = i; t->nv_din = c; tick(); t->nv_wr = 0; tick(); } fclose(n); }
	if (o["setup"]) { t->setup = 1; tick(); t->setup = 0; }
	do tick(); while (!t->vbl_tick); tick();
	t->reset = 0; load_n = apn; if (load_n > 1) printf("while loading: %ld pictures, %ld to %ld clocks (%.2f to %.2f Hz)\n", load_n - 1, apmin, apmax, 4e7 / apmax, 4e7 / apmin);
	// pre: the picture as read in the clock before the edge of ce_pix; late changes: outputs that move without ce_pix
	std::vector<unsigned char> pre; long prebad = 0, moved = 0; unsigned old_out = 0; bool old_ce = false;
	// resets=<n>: resets at any moment, the program must write the same to its ports after each as after the first start
	long nr = 0, rmark = 0, rbad = 0, rwn = 0, rcmp = 0; std::vector<unsigned> first; long rend = 0;
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, waits = 0, lates = 0, hidden = 0, hid = 0; bool phs = 0, pvs = 0;
	bool phb = 1; long dmin = 1L << 40, dmax = 0, emin = 1L << 40, emax = 0;
	long np = 0, pt = 0, pmark = 0, irqs = 0, firq = 0, hw = 0, vw = 0, hwmin = 1L << 40, hwmax = 0, vwmin = 1L << 40, vwmax = 0, hpmin = 1L << 40, hpmax = 0, nh = 0, nv = 0, on0 = 0, on1 = 0, grun = 0, rmin = 1L << 40, rmax = 0; bool blank_seen = false;
	unsigned long rs = 12345 + o["seed"]; auto rnd = [&]() { rs = rs * 6364136223846793005UL + 1442695040888963407UL; return (long)(rs >> 33); };
	while (fr < frames) {
		if (o["rp"] && fr > o["rpfrom"] && clk >= pmark) {
			if (t->pause) { o["pause"] = 0; pmark = clk + 400000 + rnd() % 14000000; }
			else if (np < o["rp"]) { np++; o["pause"] = 1; pmark = clk + 1000 + rnd() % (np % 3 ? 2400000 : 400000); }
			else pmark = 1L << 60;
			t->pause = o["pause"];
		}
		if (o["adj"] && rnd() % 9973 == 0) { o["hadj"] = rnd() & 15; o["vadj"] = rnd() & 15; if (o["adj"] > 1) { o["short"] = rnd() % 3; t->shorter = o["short"]; } t->h_adj = o["hadj"]; t->v_adj = o["vadj"]; }
		if (!t->stopped) grun++;
		if (t->irq_tick) { irqs++; if (irqs > 3) { rmin = std::min(rmin, grun); rmax = std::max(rmax, grun); } grun = 0; }
		unsigned out = t->rgb | t->hblank << 12 | t->vblank << 13 | t->hsync << 14 | t->vsync << 15;
		if (out != old_out && !(t->ce_pix && !old_ce)) moved++;
		if (t->ce_pix && !old_ce && !(old_out >> 12 & 3)) { pre.push_back(old_out >> 8 & 15); pre.push_back(old_out); }
		old_ce = t->ce_pix; old_out = out;
		if (o["resets"]) {
			if (clk == rend) t->reset = 0;
			if (T(io_w) && !t->reset) { unsigned x = (T(io_a) & 255) << 8 | T(io_d); if (nr == 0) first.push_back(x); else { if (rwn < (long)first.size()) { rcmp++; if (first[rwn] != x) rbad++; } rwn++; } }
			if (!rmark) rmark = (o["rmin"] ? 800000L : 400000L) * o["rfirst"] + rnd() % 800000;
			if (clk == rmark && nr < o["resets"]) { t->reset = 1; rend = clk + 3 + rnd() % 400; nr++; rwn = 0; long lo = o["rmin"] ? 400000L * o["rmin"] * 2 : 200000, hi = o["rmin"] ? 800000L * o["rfirst"] : 400000L * o["rfirst"]; rmark = rend + lo + rnd() % (hi - lo); }
		}
		bool ce = t->ce_pix;
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			if (t->hsync && !phs) { nh++; if (nh > 3) { hpmin = std::min(hpmin, hp); hpmax = std::max(hpmax, hp); } on0 = clk; }
			if (!t->hsync && phs && nh > 3) { hwmin = std::min(hwmin, clk - on0); hwmax = std::max(hwmax, clk - on0); }
			if (t->vsync && !pvs) { nv++; on1 = clk; }
			if (!t->vsync && pvs && nv > 1) { vwmin = std::min(vwmin, clk - on1); vwmax = std::max(vwmax, clk - on1); }
			phs = t->hsync; pvs = t->vsync;
			// where the dots of a line lie, in clocks after the start of the line sync before
			if (!t->vblank && nh > 3) { if (!t->hblank && phb) { dmin = std::min(dmin, clk - on0); dmax = std::max(dmax, clk - on0); } if (t->hblank && !phb) { emin = std::min(emin, clk - on0); emax = std::max(emax, clk - on0); } } phb = t->hblank;
			if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 8); img.push_back(t->rgb); if (!(r->top__DOT__board__DOT__sprite__DOT__pa0 & 0x40)) hid++; }
		}
		if (t->vbl_tick && t->stopped) { img.clear(); pre.clear(); }
		else if (t->vbl_tick) {
			if (fr && img != pre) prebad++; pre.clear();
			if (fr && img.size() != 248 * 192 * 2) fprintf(stderr, "frame %ld: %zu dots\n", fr, img.size() / 2);
			img.resize(248 * 192 * 2);
			if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); if (fr % 50 == 0) { fflush(ix); fflush(lg); fflush(rw); fflush(au); } fprintf(lg, "%ld frame %ld waits %ld late %ld hidden %ld\n", clk, fr, waits, lates, hid);
			if (hid) hidden++; hid = 0; waits = 0; lates = 0;
			if (fr == o["ram"]) {
				FILE *m = fopen((p + ".ram").c_str(), "wb");
#ifndef CHIP
				auto &s = r->top__DOT__board__DOT__sdram__DOT__mem;
				fwrite(&s[0], 1, 0x40000, m); fwrite(&s[0x100000], 1, 0x40000, m);
				fwrite(&r->top__DOT__board__DOT__plane0__DOT__ram__DOT__mem[0], 1, 65536, m); fwrite(&r->top__DOT__board__DOT__plane1__DOT__ram__DOT__mem[0], 1, 65536, m);
				fwrite(&r->top__DOT__board__DOT__sound__DOT__ram__DOT__mem[0], 1, 65536, m);
				fwrite(&s[0x200000], 1, 0xf0000, m);
#endif
				fclose(m);
			}
			fr++;
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
		if (o["ios"]) {
			if (T(io_w)) fprintf(lg, "%ld main %02x %02x\n", clk, T(io_a) & 255, T(io_d));
			if (T(sn_w)) fprintf(lg, "%ld snd %02x %02x\n", clk, T(sn_a) & 255, T(sn_d));
		}
		if (o["win"] && T(wn_w)) fprintf(lg, "%ld win %04x %02x\n", clk, T(io_a), T(io_d));
		if (o["subs"]) {
			if (T(sp_w)) fprintf(lg, "%ld spr %02x %02x\n", clk, T(sp_a) & 255, T(sp_d));
			if (T(p0_w)) fprintf(lg, "%ld p0 %02x %02x\n", clk, T(p0_a) & 255, T(p0_d));
			if (T(p1_w)) fprintf(lg, "%ld p1 %02x %02x\n", clk, T(p1_a) & 255, T(p1_d));
		}
		if (t->saved) fprintf(lg, "%ld saved\n", clk);
		waits += T(sp_wait); lates += T(late);
		tick(); clk++;
		if (clk % 800 == 0) { short x = (short)t->audio; fwrite(&x, 2, 1, au); }
	}
	{ t->pause = 1; FILE *n = fopen((p + ".nv").c_str(), "wb"); for (int i = 0; i < 5120; i++) { t->nv_addr = i; tick(); tick(); tick(); fputc(t->nv_q, n); } fclose(n); }
	printf("line %.4f kHz, picture %.4f Hz, %ld lines, %ld pictures with objects off for a while\n", 40000.0 / hp, 4e7 / vp, vp / hp, hidden);
	printf("pauses %ld, interrupts %ld in %ld pictures, processor clocks between two interrupts %ld to %ld\nhsync %ld to %ld clocks, every %ld to %ld; vsync %ld to %ld\n", np, irqs, fr, rmin, rmax, hwmin, hwmax, hpmin, hpmax, vwmin, vwmax);
	printf("dots of a line from %ld..%ld to %ld..%ld clocks after the line sync\n", dmin, dmax, emin, emax);
	printf("outputs changed without ce_pix %ld times, pictures different when read just before ce_pix %ld\n", moved, prebad);
	if (o["resets"]) printf("resets %ld, port writes compared with the first start %ld, different %ld\n", nr, rcmp, rbad);
	fclose(au); fclose(lg); fclose(ix); fclose(rw);
}
