// Runs the board and writes pictures, sound (s16le, 48 kHz) and port writes in the same form as cap.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dswa dswb in0 in1 in2 sys (as the program reads them), joy0-joy3 usejoy test, mame fast flip pause reset hadj vadj shorter
//         load=1 (through the loading port), rcoin=n cfrom=picture (random coin presses) plong=n (pause n lasts 12 s) raster=1 (pictures from the video output), nv=<file> nvout=<file>, script=<file>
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
	std::map<std::string, long> o = {{"dswa",0xbc},{"dswb",0xff},{"in0",255},{"in1",255},{"in2",255},{"sys",255},{"mame",1}};
	std::multimap<long, std::pair<std::string,long>> script; std::string nv, nvout;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "nv") nv = v; else if (k == "nvout") nvout = v;
		else if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom; FILE *f = fopen(argv[1], "rb"); if (!f) { fprintf(stderr, "rom\n"); return 2; }
	for (int c; (c = fgetc(f)) != EOF;) rom.push_back(c); fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw_a = o["dswa"]; t->dsw_b = o["dswb"]; t->p0 = o["in0"]; t->p1 = o["in1"]; t->p2 = o["in2"]; t->sys = o["sys"];
		t->joy_0 = o["joy0"]; t->joy_1 = o["joy1"]; t->joy_2 = o["joy2"]; t->joy_3 = o["joy3"]; t->use_joy = o["usejoy"]; t->test = o["test"];
		t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->shorter = o["shorter"]; if (!o["rpause"]) t->pause = o["pause"]; t->reset = o["reset"];
		t->as_mame = o["mame"]; t->fast_blit = o["fast"]; t->osd_flip = o["flip"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	while (!t->ram_ready) tick();
	if (o["load"]) for (size_t i = 0; i < rom.size(); i++) {
		t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; do tick(); while (t->rom_wait);
	} else {
		for (int i = 0; i < 65536; i++) { B(main_rom__DOT__mem)[i] = rom[i]; B(voice_rom__DOT__mem)[i] = rom[65536 + i]; }
		for (size_t i = 131072; i < rom.size(); i += 2) r->top__DOT__chip__DOT__mem[(i - 131072) / 2] = rom[i] | rom[i + 1] << 8;
		B(pic_top) = rom.size() - 131072;
	}
	if (nv != "") { f = fopen(nv.c_str(), "rb"); for (int i = 0; f && i < 4096; i++) { t->nv_wr = 1; t->nv_addr = i; t->nv_din = fgetc(f); tick(); } t->nv_wr = 0; if (f) fclose(f); }
	for (int i = 0; i < 1000; i++) tick();
	apply(); t->reset = 0; if (o.count("lead")) B(frame_lead) = o["lead"]; if (o.count("lag")) B(busy_lag) = o["lag"];
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	const size_t PIC = 512 * 224; std::vector<unsigned> img(PIC), last; std::vector<unsigned> scan;
	long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, early = 0, badsize = 0, held = 0; bool phs = 0, pvs = 0; double nexts = 0;
	// rpause=seed: pauses of random length at random moments. The times in the log leave them out.
	unsigned long rnd = o["rpause"]; long pnext = 0, pauses = 0;
	auto random = [&](long lo, long hi) { rnd = rnd * 6364136223846793005UL + 1442695040888963407UL; return lo + (long)((rnd >> 33) % (hi - lo)); };
	// rrst=n: n resets at random moments, every other one during a start-up. seed, rlat=max delay, up=picture with the title, su, suw = length of a start-up, with a wiped battery RAM
	const long N = o["rrst"], U = o["up"]; if (N) rnd = o["seed"] * 977 + 5; unsigned long rnd2 = o["seed"] * 31 + 7;
	long trial = 0, state = 0, wait = 0, at = -1, since = 0, ups = 0, notup = 0, inread = 0, startup = 0, wiped = 0, slow = 0; std::vector<unsigned> ref, before; bool isup = 0;
	long words[2] = {0, 0}, wrongw = 0, unused = 0, wrongu = 0, bytes = 0, wrongb = 0, voices = 0, wrongv = 0;
	auto logo = [&]() { std::vector<unsigned> v; for (int y = 0; y < 224; y++) for (int x = 60; x < 160; x++) v.push_back(img[y * 512 + x]); return v; };
	auto watch = [&]() {
		since++;
		if (ref.empty()) { if (fr >= U) {                      // the title of the undisturbed start: lit, and still for two pictures
			auto v = logo(); long lit = 0; for (auto q : v) lit += q != 0;
			if (lit > 6000 && v == before) { ref = v; isup = 1; printf("title at picture %ld: %ld of %zu dots lit\n", fr, lit, v.size()); fwrite(img.data(), 4, PIC, rw); fprintf(ix, "%ld 0\n", pics++); }
			before = v; if (fr > 4 * U) { printf("NO TITLE\n"); exit(1); } } }
		else if (!isup && !t->reset && logo() == ref) { isup = 1; slow = std::max(slow, since); }
	};
	auto frame = [&]() {
		const bool turn = o["flip"] & 1;
		if (o["raster"]) { if (scan.size() != PIC) badsize++; img = scan; img.resize(PIC); scan.clear(); }
		else for (int y = 0; y < 224; y++) for (int x = 0; x < 512; x++) {
			bool fl = B(flip) ^ turn; int yy = fl ? 255 - (y + 16) : y + 16, xx = fl ? 511 - x : x;
			unsigned w = B(frame_buffer__DOT__mem)[yy << 8 | xx >> 1], d = xx & 1 ? w & 65535 : w >> 16, R = d >> 10, G = d >> 5 & 31, Bl = d & 31;
			img[y * 512 + x] = B(show) ? (R << 2 | R >> 4) << 16 | (G << 3 | G >> 2) << 8 | (Bl << 3 | Bl >> 2) : 0;
		}
		if (o["rrst"]) { watch(); fr++; o["reset"] = t->reset; apply(); return; }
		if (img != last) { fwrite(img.data(), 4, PIC, rw); last = img; pics++; }
		bool drawing = o["mame"] ? B(blitter__DOT__st) != 0 : B(blit_busy);
		fprintf(ix, "%ld %d\n", pics - 1, drawing); fprintf(lg, "%.3f frame %04lx 00\n", (clk - held) / 40.0, fr); fr++;
		auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
		apply();
	};
	const bool raster = o["raster"], leap = !raster && !(o.count("leap") && !o["leap"]);
	if (o["rpause"]) pnext = random(4000000, 60000000);
	long coins = 0, cnext = 0, cpaused = 0, cmin = 1L << 40, cmax = 0; bool cdown = 0;
	long pcs = 0, pcm = 0, rlen = 0; bool finished = 0, helper = 0; bool prd = 0, pio = 0; unsigned pdin = 0, paddr = 0, pctrl = 0;
	t->rlat_on = o["rlat"] != 0; t->fault = o["fault"];
	while (N ? !finished : fr < frames) {
		if (t->rlat_on) { rnd2 = rnd2 * 6364136223846793005UL + 1442695040888963407UL; t->rlat = (rnd2 >> 40) % o["rlat"]; }
		if (N && !ref.empty()) {
			const long F = 40000000 / 59;
			if (rlen) { if (--rlen == 0) { o["reset"] = t->reset = 0; since = 0; isup = 0; } }
			else if (state == 0) {                                  // the game runs: next trial
				if (trial == N) finished = 1;
				else {
					helper = !(trial & 1); bool wipe = helper && trial % 6 == 0;
					at = clk + random(1, 100 * F); state = helper ? 1 : 2; wait = wipe;
				}
			}
			else if (clk >= at && state == 1) {                     // starts a start-up that the reset will hit
				if (wait) { wiped++; for (int i = 0; i < 4096; i++) B(ram__DOT__mem)[i] = random(0, 256); }
				o["reset"] = t->reset = 1; rlen = 1000; at = clk + 1000 + random(1, (wait ? o["suw"] : o["su"]) * F); state = 2;
			}
			else if (clk >= at && state == 2 && (!(trial & 2) || B(active))) {
				inread += B(active); startup += !isup; o["reset"] = t->reset = 1; rlen = random(1, 2000); state = 3;
			}
			else if (state == 3 && (isup || since > 3 * U)) {
				if (isup) ups++; else { notup++; printf("NOT UP after reset %ld\n", trial); }
				fwrite(img.data(), 4, PIC, rw); fprintf(ix, "%ld 0\n", pics++);
				trial++; state = 0;
			}
		}
		if (pnext && clk >= pnext) { t->pause = !t->pause; pauses += t->pause; pnext = clk + (t->pause ? (pauses == o["plong"] ? 480000000 : random(1, 12000000)) : random(4000000, 60000000)); }
		if (o["rcoin"] && fr > o["cfrom"]) {                                 // presses of coin 1 of 0.02 to 2 s, every other one short
			if (!cnext) cnext = clk + 1;
			if (clk >= cnext && (cdown || coins < o["rcoin"])) {
				cdown = !cdown; coins += cdown; o["joy0"] = t->joy_0 = cdown << 9; if (cdown && t->pause) cpaused++;
				long w = cdown ? (coins & 1 ? random(800000, 4000000) : random(800000, 80000000)) : random(800000, 40000000); cnext = clk + w;
				if (cdown) { cmin = std::min(cmin, w); cmax = std::max(cmax, w); }
			}
		}
		// script "pc 1": coin 1 pressed and let go in a pause; "pc 2": pressed before the pause, let go in it
		if (o["pc"]) { pcs = clk; pcm = o["pc"]; o["pc"] = 0; }
		if (pcm) {
			long x = clk - pcs; bool on = pcm == 1 ? x > 2000000 && x < 6000000 : x < 4000000, pa = x > (pcm == 1 ? 0 : 200000) && x < 8000000;
			o["pause"] = t->pause = pa; o["joy0"] = t->joy_0 = on << 9; if (x > 8000000) pcm = 0;
		}
		const bool stopped = !B(run);
		if (B(out)) { unsigned a = B(a) & 255; fprintf(lg, "%.3f out %02x %02x\n", (clk - held) / 40.0, a, B(dout)); if (a == 0x95 && B(blit_busy)) early++; }
		// four clocks in one when nothing goes on between the clock enables
		int st = B(blitter__DOT__st);
		t->leap = leap && !rlen && !t->reset && !(B(div) & 3) && (st == 0 || (st == 2 && !B(blitter__DOT__due))) && !B(active) && !B(cpu_want) && B(cpu_addr) == B(cpu_addr_old);
		t->clk = 0; t->eval();
		if (r->top__DOT__mem_rd_ok) {                                       // every word from the SDRAM
			size_t q = 131072 + 2UL * r->top__DOT__mem_rd_addr; unsigned want = q + 1 < rom.size() ? rom[q] | rom[q + 1] << 8 : r->top__DOT__mem_q;
			bool used = !t->reset && (B(owner) || B(blitter__DOT__st) == 1), bad = r->top__DOT__mem_q != want;
			if (used) { words[B(owner)]++; wrongw += bad; } else { unused++; wrongu += bad; }
		}
		{                                                                   // every byte of program and samples, as the processor took it
			bool rd = !B(mreq_n) && !B(rd_n), io = B(io_rd); unsigned ad = B(a);
			if (prd && (!rd || ad != paddr) && paddr < 0xf000 && !t->reset) { bytes++; wrongb += pdin != rom[paddr]; }
			if (pio && !io && !(paddr & 0x80) && !t->reset) { voices++; wrongv += pdin != rom[65536 + ((pctrl >> 4 & 1) << 15 | (paddr & 127) << 8 | paddr >> 8)]; }
			prd = rd; pio = io; paddr = ad; pdin = B(din); pctrl = B(ctrl);
		}
		bool vb = B(irq_tick) && B(run), ce = t->ce_pix;
		clk += t->leap ? 4 : 1; if (stopped) held += t->leap ? 4 : 1; t->clk = 1; t->eval();
		if (clk >= nexts) { short x = (short)t->audio; fwrite(&x, 2, 1, au); nexts += 40e6 / 48e3; }
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			phs = t->hsync; pvs = t->vsync;
			if (raster && !t->hblank && !t->vblank) scan.push_back(t->rgb);
		}
		if (vb) frame();
	}
	printf("line %.4f kHz, picture %.4f Hz, %.1f lines, blits started while busy %ld, pictures of a wrong size %ld\n", 40000.0 / hp, 40e6 / vp, (double)vp / hp, early, badsize);
	printf("SDRAM words %ld blitter + %ld processor, wrong %ld; not used %ld, of these wrong %ld; program bytes %ld, wrong %ld; sample bytes %ld, wrong %ld\n", words[0], words[1], wrongw, unused, wrongu, bytes, wrongb, voices, wrongv);
	if (N) printf("%ld resets: %ld during start-up, %ld in the middle of a read, %ld starts with a wiped battery RAM; came up %ld, not %ld, slowest %ld pictures; %ld pictures\n", trial, startup, inread, wiped, ups, notup, slow, fr);
	if (pauses) printf("%ld pauses, %.1f s in all\n", pauses, held / 40e6);
	if (coins) {
		printf("%ld coin presses, %.3f to %.3f s, %ld of them in a pause; RAM bytes with this number:", coins, cmin / 40e6, cmax / 40e6, cpaused);
		for (int i = 0; i < 4096; i++) if (B(ram__DOT__mem)[i] == coins || B(ram__DOT__mem)[i] == coins / 10 * 16 + coins % 10) printf(" %03x", i);
		printf("; f3cd %d\n", B(ram__DOT__mem)[0x3cd]);
	}
	if (nvout != "") { f = fopen(nvout.c_str(), "wb"); fwrite(&B(ram__DOT__mem)[0], 1, 4096, f); fclose(f); }
	fclose(au); fclose(lg); fclose(ix); fclose(rw);
}
