// Runs the board, compares every picture with the model of the board's picture rules and
// saves pictures, sound (s16le, 48 kHz), memories and register writes in the same form as
// mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw0 dsw1 in0 in1 in2 wheel accel, joy joy1 stick rstick paddle spin usejoy (MiSTer controls), hadj vadj pause reset waits, script=<file>
//   chk=seed: the SDRAM is busy at random, resets=n at random moments, every program word the 68000 takes is compared with the ROM
//   pseed=seed: npause pauses at random moments; pictures, times and logs do not count while the game is paused (real=1: they do, for inputs in a pause)
//   load=1: the ROMs go through the loader of the core and not straight into the memory
//   pix=0, ram=0 or snd=0: do not save them.  every=n: memories only every n frames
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
extern "C" {
#include "model.c"
}
#define T(x) r->top__DOT__##x
#define B(x) r->top__DOT__board__DOT__##x
#define V(x) B(video__DOT__##x)
static const long HT = 384, VT = 264, PD = 9, W = 256, H = 224, LEN = 0x168000;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw0",0xFF},{"dsw1",0x53},{"in0",0xDF},{"in1",0xFF},{"in2",0xFF},{"wheel",0x80},{"lead",0},{"pix",1},{"ram",1},{"snd",1},{"every",1},{"npause",100},{"gap",18000000},{"waits",1},{"lock",0},{"nolock",0},{"old",0},{"lgap",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(LEN, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, LEN, f) != (size_t)LEN) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw0 = o["dsw0"]; t->dsw1 = o["dsw1"]; t->in0 = o["in0"]; t->in1 = o["in1"]; t->in2 = o["in2"]; t->wheel = o["wheel"]; t->pedal = o["accel"]; t->waits = o["waits"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->stick_0 = o["stick"]; t->stick_r = o["rstick"]; t->paddle = o["paddle"]; t->spin = o["spin"]; t->speed = o["speed"];
		t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; if (!o["pseed"]) t->pause = o["pause"]; t->reset = o["reset"]; };
	long edgebad = 0, edgen = 0;     // the picture just before the clock edge that takes it
	auto tick = [&]() { bool e = t->ce_pix; unsigned c = t->rgb; int b = t->hblank << 1 | t->vblank; t->clk = 0; t->eval(); if (e) { edgen++; edgebad += !t->ce_pix || t->rgb != c || (t->hblank << 1 | t->vblank) != b; } t->clk = 1; t->eval(); };
	apply(); t->reset = 1; t->loading = 1; t->nolock = o["nolock"]; t->locked = 0;
#ifdef STRICT
	tick(); if (o["old"]) { T(chip__DOT__cl) = 3; T(chip__DOT__bl) = 8; T(chip__DOT__wsingle) = 0; T(chip__DOT__mode) = T(chip__DOT__pall) = T(chip__DOT__up) = 1; T(chip__DOT__nref0) = 8; }
#endif
	for (long i = 0; i < o["lock"]; i++) tick();     // the clock is not good yet
	t->locked = 1; long up = 0; for (; up < 20000 && t->rom_wait; up++) tick(); printf("memory ready %ld clocks after the lock\n", up);
	for (long i = 0; i < LEN; i++) {
		if (!o["load"] && (i < 0xE0000 || i >= 0xE8000)) continue;
		t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; long n = 0; while (t->rom_wait && ++n < 20000) tick(); for (long k = o["lgap"] ? rand() % o["lgap"] : 0; k > 0; k--) tick(); }
	long wrong = 0, loadrefs = T(chip__DOT__refs); for (long i = 0; i < 100; i++) tick();
	for (long i = 0; i < LEN; i++) {
		if (i >= 0xE0000 && i < 0xE8000) continue;
		long d = i < 0x20000 ? i : i < 0xE0000 ? i + 0xE0000 : i - 0xE8000 + 0x200000;
		auto &w = T(chip__DOT__mem)[d >> 1]; int s = d & 1 ? 0 : 8;
		if (o["load"]) wrong += ((w >> s) & 255) != rom[i]; else w = (w & ~(255 << s)) | rom[i] << s; }
	// MAME starts at the vertical blanking
	for (long i = 0; i < HT * VT * PD; i++) { tick(); if (t->vbl_tick) break; }
	for (long i = 0; i < HT * VT * PD - o["lead"]; i++) tick();
	t->loading = 0; t->reset = 0;
	for (long i = 0; i < o["lead"]; i++) tick();
	apply();
	auto gz = [&](const char *e) { return popen(("gzip -1 > " + p + e).c_str(), "w"); };
	long refs0 = T(chip__DOT__refs);
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = gz(".raw.gz"), *rm = gz(".ram.gz");
	std::vector<unsigned short> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, late_t = 0, late_s = 0, dogs = 0, waited[2] = {0, 0}, acc[2] = {0, 0};
	std::map<long, long> hps, vps, hws, vws; long hup = 0, vup = 0; bool phs = 0, pvs = 0, pas = 0; long au_n = 0, edges = 0, busy = 0, maxbusy = 0;
	std::map<int, long> when[5];
	std::vector<unsigned char> dump[3], tabs[3]; for (auto &d : dump) d.assign(0x20000, 0);
	// the sprite table of the board: a place that is not written keeps what it had
	for (auto &d : tabs) { d.assign(0x20000, 0); for (int i = 0; i < 256; i++) d[0x15001 + i * 16] = i; }
	long good = 0, mid = 0, other = 0; std::vector<std::pair<long,long>> list, mlist; std::vector<unsigned short> want(W * H), w2(W * H);
	auto take = [&](std::vector<unsigned char> &d) {
		unsigned char *q = d.data();
		for (int i = 0; i < 0x8000; i++) { q[2 * i] = V(ram_chr__DOT__hi__DOT__mem)[i]; q[2 * i + 1] = V(ram_chr__DOT__lo__DOT__mem)[i]; } q += 0x10000;
		for (int i = 0; i < 0x1000; i++) { q[2 * i] = V(ram_name__DOT__hi__DOT__mem)[i]; q[2 * i + 1] = V(ram_name__DOT__lo__DOT__mem)[i]; q[0x2001 + 2 * i] = V(ram_col__DOT__mem)[i]; } q += 0x4000;
		for (int i = 0; i < 0x800; i++) q[2 * i + 1] = V(ram_scr__DOT__mem)[i]; q += 0x1000;
		#define S(k) for (int i = 0; i < 256; i++) q[i * 16 + 2 * k + 1] = V(words__BRA__##k##__KET____DOT__ram__DOT__mem)[i];
		S(0) S(1) S(2) S(3) S(4) S(5) S(6) S(7) q += 0x1000;
		for (int i = 0; i < 0x800; i++) { q[4 * i + 1] = V(ram_palh__DOT__mem)[i]; q[4 * i + 3] = V(ram_pall__DOT__mem)[i]; } q += 0x2000;
		for (int i = 0; i < 0x4000; i++) { q[2 * i] = B(ram_hi__DOT__mem)[i]; q[2 * i + 1] = B(ram_lo__DOT__mem)[i]; }
	};
	int wait = 0, skip = 0;
	// every write of the program to the video memories, with its line counted from line 240, for this picture and the last one
	struct Wr { short li; unsigned at; unsigned char d; }; std::vector<Wr> wr[3]; std::vector<unsigned char> table(tabs[0]); int lastv = -1; long since = 0, exact = 0;
	std::vector<char> ok;
	auto replay = [&](const std::vector<unsigned char> &d0, const std::vector<unsigned char> &d1, const unsigned char *tab) {
		// each line drawn with the memories as they were about when the board read them; sprites with the characters of their drawing time
		std::vector<std::vector<unsigned char>> cs{d0}; { std::vector<unsigned char> c(d0); size_t k = 0; for (int l = 0; l < 24; l += 2) { bool ch = 0; for (; k < wr[0].size() && wr[0][k].li < l + 2; k++) if (wr[0][k].at < 0x10000) { c[wr[0][k].at] = wr[0][k].d; ch = 1; } if (ch) cs.push_back(c); } }
		ok.assign(W * H, 0); std::vector<unsigned short> w(W * H);
		for (auto &c : cs) { std::vector<unsigned char> m(d1); size_t k = 0; bool ch = 1;
			auto keep = [&](int l, bool dr) { if (dr) draw(m.data(), tab, c.data(), 1, w.data());
				for (int y = l - 26; y <= l - 21; y++) if (y >= 16 && y < 240) for (int x = 0, i = (y - 16) * W; x < W; x++, i++) ok[i] |= img[i] == w[i]; };
			auto look = [&](int l) { keep(l, 1); };
			for (int l = 0; l < 264; l++) { size_t e = k; while (e < wr[1].size() && wr[1][e].li < l) e++;
				size_t step = (e - k + 15) / 16, n = 0; for (; k < e; k++) { m[wr[1][k].at] = wr[1][k].d; ch = 1; if (step && ++n % step == 0) { look(l); ch = 0; } }
				keep(l, ch); ch = 0; } }
		long left = 0; for (int i = 0; i < W * H; i++) left += !ok[i]; return left; };
	// pseed
	unsigned long long prnd = o["pseed"] * 0x9E3779B97F4A7C15ull; auto pn = [&](unsigned n) { prnd ^= prnd << 13; prnd ^= prnd >> 7; prnd ^= prnd << 17; return (unsigned)(prnd >> 20) % n; };
	long rc = 0, heldc = 0, npaused = 0, nextp = 350L * 912384, holds = 0, heldpics = 0, heldbad = 0; std::vector<unsigned short> first; bool washeld = false;
	// chk
	unsigned long long rnd = o["chk"] * 0x9E3779B97F4A7C15ull; auto rn = [&](unsigned n) { rnd ^= rnd << 13; rnd ^= rnd >> 7; rnd ^= rnd << 17; return (unsigned)(rnd >> 20) % n; };
	long words = 0, wrongw = 0, starts = 0, midread = 0, nres = 0, nextr = 3000000, endr = -1, held = 0, order = 0, lastw = -1; int firstw = 9; bool wascpu = true;
	while (fr < frames) {
		if (rnd) {
			if (B(sdram__DOT__st) == 0 && B(ready) && rn(4) == 0) { B(sdram__DOT__st) = 1 + rn(6); B(sdram__DOT__is_a) = B(sdram__DOT__is_b) = B(sdram__DOT__is_w) = 0; }
			if (endr < 0 && nres < o["resets"] && clk >= nextr && (nres % 2 || B(busy))) { t->reset = 1; midread += B(busy); nres++; endr = clk + 1 + (rn(3) ? rn(40) : rn(400000)); }
			if (endr >= 0 && clk >= endr) { t->reset = 0; endr = -1; nextr = clk + 2000 + (rn(4) ? rn(300000) : rn(9000000)); }
		}
		if (prnd && npaused < o["npause"] && rc >= nextp) { t->pause = !t->pause; if (t->pause) npaused++; nextp = rc + (t->pause ? pn(4) ? pn(8000000) : pn(900000) : pn(o["gap"])); }
		if (prnd && npaused >= o["npause"] && rc >= nextp) t->pause = 0;
		bool still = V(held); tick(); rc++; if (still && !o["real"]) heldc++; else { clk++; since++; }
		if (rnd) {
			bool now = B(as) && B(in_rom) && B(rwn) && B(dtack); held = now ? held + 1 : 0;
			if (held >= 3) { unsigned at = (unsigned)B(a) << 1; unsigned w = at < 0x20000 ? at : at - 0x100000 + 0x20000; unsigned want = rom[w] << 8 | rom[w + 1];
				if (B(din) != want && wrongw++ < 20) fprintf(stderr, "wrong word at %06x: %04x, ROM %04x, clock %ld, after reset %ld\n", at, (unsigned)B(din), want, clk, nres);
				if (held == 3) { words++; if (firstw < 4) { if (at != (unsigned)firstw * 2) order++; if (++firstw == 4) starts++; } } }
			if (B(cpu_rst)) firstw = 0;
		}
		if (V(v) != lastv) { lastv = V(v); if (!V(held) && lastv > 224 && lastv <= 240) { static std::vector<unsigned char> now(0x20000); take(now); int b = (lastv - 225) * 16; for (int i = b; i < b + 16; i++) { const unsigned char *e = &now[0x15000 + i * 16]; memcpy(&table[0x15000 + e[1] * 16], e, 16); } } }
		if (B(we)) { unsigned a = (unsigned)B(a) << 1, d = B(dout); if (!(B(we) & 2)) d &= 255; if (!(B(we) & 1)) d &= 0xFF00;
			if (a == 0xF0010) fprintf(lg, "%ld latch %05x %x\n", clk, a, d); if (a == 0xF0020) fprintf(lg, "%ld adc %05x %x\n", clk, a, d); if (a == 0xF8000) fprintf(lg, "%ld ctrl %05x %x\n", clk, a, d);
			int k = (a >> 16) == 0x20 ? 0 : (a >> 16) == 0x21 ? 1 : (a >> 16) == 0x30 ? 2 : (a >> 16) == 0x31 ? 3 : (a >> 13) == 0x70 ? 4 : -1; if (k >= 0) { when[k][V(v)]++; int w = B(we); unsigned at = k == 0 ? a & 0xFFFE : k == 1 ? 0x10000 + (a & 0x3FFE) : k == 2 ? 0x14000 + (a & 0xFFE) : k == 3 ? 0x15000 + (a & 0xFFE) : 0x16000 + (a & 0x1FFE);
				short li = since / (HT * PD); if ((w & 2) && (k == 0 || (k == 1 && !(a & 0x2000)))) wr[2].push_back({li, at, (unsigned char)(d >> 8)}); if (w & 1) wr[2].push_back({li, at + 1, (unsigned char)d}); } }
		// 68000: how many half cycles after the strobe comes the answer
		if (B(phi2)) { if (B(as)) { if (!pas) { edges = 0; acc[!B(in_rom)]++; } edges++; if (edges >= 2 && !B(dtack)) waited[!B(in_rom)]++; } pas = B(as); }
		if (B(sound__DOT__wr1)) { int a = B(sound__DOT__a), d = B(sound__DOT__dout); const char *n = (a >> 8) == 0x98 ? "scc" : (a >> 12) == 10 ? "ym" : (a >> 12) == 11 ? "pcm" : (a >> 12) == 12 ? "bank" : 0;
			if (n) fprintf(lg, "%ld %s %05x %x\n", clk, n, a, d); }
		late_t += B(late_t); late_s += B(late_s); dogs += B(dog);
		if (V(st)) busy++; else { if (busy > maxbusy && fr > 1) maxbusy = busy; busy = 0; }
		if (o["snd"] && clk * 48000 / 55296000 > au_n) { au_n++; short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (t->ce_pix) {
			if (t->hsync && !phs) { if (lhs) hps[rc - lhs]++; lhs = rc; hup = rc; }
			if (!t->hsync && phs) hws[rc - hup]++;
			if (t->vsync && !pvs) { if (lvs) vps[rc - lvs]++; lvs = rc; vup = rc; }
			if (!t->vsync && pvs) vws[rc - vup]++;
			phs = t->hsync; pvs = t->vsync;
			if (!t->hblank && !t->vblank) { unsigned c = t->rgb; img.push_back((c >> 19 & 31) | (c >> 11 & 31) << 5 | (c >> 3 & 31) << 10); }
		}
		if (t->vbl_tick && V(held) && !o["real"]) {      // a picture of a pause has ended; after the first all are alike
			if (img.size() == (size_t)(W * H)) { heldpics++; if (washeld) heldbad += img != first; first = img; washeld = true; } else if (washeld) heldbad++; wait = 0; skip = 6; }
		else if (t->vbl_tick) {
			if (washeld) { holds++; washeld = false; }
			wait = 6; fprintf(lg, "%ld frame %04lx 0\n", clk, fr);
			std::swap(dump[0], dump[1]); std::swap(dump[1], dump[2]); take(dump[2]); std::swap(tabs[0], tabs[1]); std::swap(tabs[1], tabs[2]); tabs[2] = table; since = 0; std::swap(wr[0], wr[1]); std::swap(wr[1], wr[2]); wr[2].clear();
			if (o["ram"] && fr % o["every"] == 0) fwrite(dump[2].data(), 1, 0x20000, rm);
		}
		if (skip && !--skip) img.clear();
		if (wait && !--wait) {
			if (fr && img.size() != (size_t)(W * H)) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size());
			img.resize(W * H);
			if (fr > 3) {
				auto &d0 = dump[0], &d1 = dump[1], &d2 = dump[2]; auto diff = [&](std::vector<unsigned short> &x) { long n = 0; for (int i = 0; i < W * H; i++) n += img[i] != x[i]; return n; };
				draw(d2.data(), tabs[0].data(), d1.data(), 1, want.data()); long n = diff(want);
				if (!n) good++; else if (!replay(d0, d1, tabs[0].data())) { exact++; if (mlist.size() < 6) mlist.push_back({fr, n}); } else {
					// a program that writes while the picture is shown: old and new values, one of them per dot
					// (each of the memories may be old or new)
					static const int part[5] = {0, 0x10000, 0x14000, 0x16000, 0x18000};
					long left = 0; for (int i = 0; i < W * H; i++) left += !ok[i]; long strict = left; left = 0; std::vector<unsigned char> mix(d2);
					auto may = [&](const unsigned char *t, const unsigned char *c) { draw(t, tabs[0].data(), c, 1, w2.data()); for (int i = 0; i < W * H; i++) ok[i] |= img[i] == w2[i]; };
					for (int m = 0; m < 16; m++) { for (int k = 0; k < 4; k++) { auto &q = m >> k & 1 ? d1 : d2; memcpy(&mix[part[k]], &q[part[k]], (k == 3 ? 0x18000 : part[k + 1]) - part[k]); }
						may(mix.data(), d1.data()); if (memcmp(d0.data(), d1.data(), 0x10000)) may(mix.data(), d0.data()); }
					for (int i = 0; i < W * H; i++) left += !ok[i];
					if (left) { other++; if (list.size() < 100 && fr > 200) { list.push_back({fr, left});
						FILE *o = fopen((p + ".odd" + std::to_string(fr)).c_str(), "wb"); fwrite(d0.data(), 1, 0x20000, o); fwrite(d1.data(), 1, 0x20000, o); fwrite(d2.data(), 1, 0x20000, o); fwrite(tabs[0].data(), 1, 0x20000, o); fwrite(tabs[1].data(), 1, 0x20000, o); fwrite(img.data(), 2, W * H, o); for (int k = 0; k < 2; k++) { long n = wr[k].size(); fwrite(&n, 8, 1, o); fwrite(wr[k].data(), sizeof(Wr), n, o); } fclose(o); fprintf(stderr, "%ld: line by line %ld, both %ld\n", fr, strict, left); } } else { mid++; if (mlist.size() < 6) mlist.push_back({fr, n}); }
				}
			}
			if (o["pix"] && img != last) { fwrite(img.data(), 2, img.size(), rw); last = img; pics++; }
			img.clear(); fprintf(ix, "%ld\n", pics - 1); fr++;
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
	}
	printf("picture taken just before the edge: %ld dots, %ld wrong\n", edgen, edgebad);
	if (prnd) printf("pauses %ld, stops of the game %ld, pictures in pauses %ld, not steady %ld, clocks standing still %.3f pictures\n", npaused, holds, heldpics, heldbad, heldc / 912384.0);
	if (rnd) printf("program words taken %ld, wrong clocks %ld; resets %ld (%ld in the middle of a read), restarts that took 0, 2, 4, 6 first %ld, other order %ld\n", words, wrongw, nres, midread, starts, order);
	auto show = [&](const char *n, std::map<long,long> &m, double k) { printf("%s", n); for (auto &q : m) printf(" %.4f x%ld", q.first / k, q.second); printf("\n"); };
	long hp = hps.begin()->first, vp = vps.begin()->first;
	printf("line %.4f kHz, picture %.4f Hz\n", 55296.0 / hp, 55296000.0 / vp);
	show("  line length in dots:", hps, 9); show("  line sync in dots:", hws, 9); show("  picture length in lines:", vps, 9 * 384); show("  picture sync in lines:", vws, 9 * 384);
	printf("  against the board's picture rules: equal %ld, changed by the program meanwhile and equal line by line %ld, old or new values %ld, other %ld", good, exact, mid, other); for (auto &q : mlist) printf(" m%ld:%ld", q.first, q.second); for (auto &q : list) printf(" %ld:%ld", q.first, q.second); printf("\n");
	printf("  lines not finished %ld, sprite pictures not finished %ld, longest drawing %.1f %% of a picture; watchdog %ld\n", late_t, late_s, maxbusy * 100.0 / (HT * VT * PD), dogs);
	printf("  68000: %ld ROM accesses, %ld waits; %ld others, %ld waits; SDRAM: %ld rules broken, %.1f refreshes per 64 ms", acc[0], waited[0], acc[1], waited[1], (long)T(chip__DOT__bad), (T(chip__DOT__refs) - refs0) * 3538944.0 / clk);
	if (o["load"]) printf(", %ld bytes loaded, %ld wrong, %ld refreshes in the load", LEN - 0x8000, wrong, loadrefs);
#ifdef STRICT
	printf("; strict chip: %u only for slow chips, %u rows opened too early", T(chip__DOT__tight), T(chip__DOT__early));
#endif
	printf("\n");
	const char *nm[] = {"characters", "tiles", "scroll", "sprites", "colours"};
	for (int i = 0; i < 5; i++) { long vis = 0, all = 0, dma = 0; for (auto &q : when[i]) { all += q.second; if (q.first >= 16 && q.first < 240) vis += q.second; if (q.first >= 224 && q.first < 240) dma += q.second; } printf("  %s: %ld writes, %ld while the picture is shown, %ld on lines 224-239\n", nm[i], all, vis, dma); }
	fclose(au); fclose(lg); fclose(ix); pclose(rw); pclose(rm);
}
