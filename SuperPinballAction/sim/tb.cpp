// Runs the board and writes pictures, sound (s16le, 48 kHz), memories and register
// writes in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 p1 p2 sys, joy joy1 usejoy (MiSTer controls), hadj vadj pause reset flip shake, script=<file>
//   load=1: the ROMs go through the loader of the core and not straight into the memory
//   rpause=seed: pauses at random clocks, of random length. Pictures, sound and clocks count without them
//   radj=seed: H and V position changed at random clocks.  edge=1: the outputs again, read before the clock edge at which ce_pix is 1
//   words=1: every program word and sample read against the ROM.  rmem=seed: SDRAM turns taken away at random, half of them, now and then up to 40 together
//   rrst=seed, cycles=n: power on to the title, then n times: coin, start, play, RESET, title, reset, RESET at a random moment of the start-up, title
//   pgap=n: about n/2 pictures between the pauses.  plong=n: one of them lasts n pictures
//   lock=n: the clock is steady only after n clocks, the memory chip takes no command before that. blind=1: the core is not told.  first=n: clocks before the first byte
//   pix=0, ram=0 or snd=0: do not save them.  every=n: memories only every n frames
// script lines: "frame name value", or name memXXXX: the word at 40000 + XXXX of the work memory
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
#define T(x) r->top__DOT__##x
#define B(x) r->top__DOT__board__DOT__##x
static const long HT = 720, VT = 262, PD = 4, W = 512, H = 224;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw1",0xFF},{"dsw2",0xFF},{"p1",0xFF},{"p2",0xFF},{"sys",0xFC},{"lead",0},{"pix",1},{"ram",1},{"snd",1},{"every",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x1F0000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"]; t->flip = o["flip"]; t->shake_on = o["shake"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; if (!o["radj"]) { t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; } if (!o["rpause"]) t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1; t->steady = t->chip_ok = 1; t->loading = 0;
	if (o["lock"]) {
		t->chip_ok = 0; t->steady = o["blind"]; for (long i = 0; i < o["lock"]; i++) tick();
		t->chip_ok = t->steady = 1; for (long i = 0; i < 500000; i++) tick();
		printf("clock steady after %ld clocks: before the load the chip reads %d words at a time\n", o["lock"], (int)T(chip__DOT__bl));
	}
	t->loading = 1; for (long i = 0; i < 2 + o["first"]; i++) tick();
	while (t->rom_wait) tick();
	size_t n = o["load"] ? rom.size() : 0x50000;
	for (size_t i = 0; i < n; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; while (t->rom_wait) tick(); }
	t->rom_wr = 0; long wrong = 0; printf("after the load the chip reads %d words at a time\n", (int)T(chip__DOT__bl));
	for (long i = 0; i < 100; i++) tick();
	auto put = [&](long d, unsigned char b) { auto &w = T(chip__DOT__mem)[d >> 1]; int s = (d & 1) * 8;
		if (o["load"]) wrong += ((w >> s) & 255) != b; else w = (w & ~(255 << s)) | b << s; };
	for (long i = 0; i < 0x20000; i++) put(0x180000 + i, rom[0x50000 + i]);
	for (long i = 0; i < 0x180000; i++) {
		unsigned char b = rom[0x70000 + i]; long d;
		if (i >> 19 == 1) { d = 0x80000 | (i & 0x3FFE0) << 1 | (i >> 1 & 7) << 3 | (i >> 4 & 1) << 2 | (i & 1) << 1 | (~i >> 18 & 1);
			unsigned char c = 0; for (int k = 0; k < 8; k++) c |= (b >> k & 1) << (7 - k); b = c; }
		else d = (i & ~0x3FL) | (i >> 2 & 7) << 3 | (i >> 5 & 1) << 2 | (i & 3);
		put(d, b);
	}
	if (o["break"]) for (int i = 0; i < 0x4000; i += 64) rom[i + 1] ^= 1, rom[0x40000 + i] ^= 1;   // to see that words=1 finds faults
	// MAME starts at the vertical blanking
	for (long i = 0; i < HT * VT * PD; i++) { tick(); if (t->vbl_tick) break; }
	for (long i = 0; i < HT * VT * PD - o["lead"]; i++) tick();
	t->loading = 0; t->reset = 0;
	for (long i = 0; i < o["lead"]; i++) tick();
	apply();
	auto gz = [&](const char *e) { return popen(("gzip -1 > " + p + e).c_str(), "w"); };
	long refs0 = T(chip__DOT__refs);
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = gz(".raw.gz"), *rm = gz(".ram.gz");
	std::vector<unsigned short> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, late = 0, lframes = 0, oddpix = 0; bool phs = 0, pvs = 0, pk = 0, lf = 0;
	std::map<long, long> st[7]; bool phb = 0, pvb = 0; int cred = -1, ins = -1;
	std::map<int, long> when[5]; long au_n = 0;
	unsigned long long rnd = o["rpause"] * 0x9E3779B97F4A7C15ull; long pnext = 0, npause = 0, nstop = 0;
	auto rn = [&](long n) { rnd ^= rnd << 13; rnd ^= rnd >> 7; rnd ^= rnd << 17; return (long)(rnd % n); };
	long anext = 0, nadj = 0, run = 0, nlin = 0, esame = 0, ediff = 0; bool ohb = 0, ovb = 0; std::vector<unsigned short> pre, preL; std::map<long, long> ndot, nlines;
	if (o["radj"]) { rnd = o["radj"] * 0x9E3779B97F4A7C15ull; anext = 1 + rn(600000); }
	long pgap = o["pgap"] ? o["pgap"] : 40; if (o["rpause"]) pnext = 1 + rn(pgap * 754560);
	long wmain = 0, wmbad = 0, wsnd = 0, wsbad = 0, wsmp = 0, wpbad = 0, taken = 0, turns = 0; int burst = 0; bool oasn = 1, ord = 1; unsigned long long mr = (o["rmem"] + 77) * 0x9E3779B97F4A7C15ull;
	auto mrn = [&](long n) { mr ^= mr << 13; mr ^= mr >> 7; mr ^= mr << 17; return (long)(mr % n); };
	// resets
	std::vector<long> refw, seqw; std::vector<size_t> titles; long rphase = 0, since = 0, goal = 600, cyc = 0, rlen = 0, nres[3] = {0, 0, 0}, up[3] = {0, 0, 0}, pre_ok = 0, pre_bad = 0, inres = 0; int kind = 0; bool stopall = 0;
	unsigned long long rr = (o["rrst"] + 5) * 0x9E3779B97F4A7C15ull; long at = -1;
	auto rrn = [&](long n) { rr ^= rr << 13; rr ^= rr >> 7; rr ^= rr << 17; return (long)(rr % n); };
	auto hash = [&](const std::vector<unsigned short> &q) { size_t h = 1469598103u; for (auto v : q) h = (h ^ (v & 0xFFF)) * 1099511628211ull; return h; };
	auto prefix = [&]() { size_t n = std::min(refw.size(), seqw.size()); bool ok = 1; for (size_t i = 0; i < n; i++) ok &= refw[i] == seqw[i]; (ok ? pre_ok : pre_bad)++; return ok; };
	while (fr < frames && !stopall) {
		if (o["rmem"]) { if (B(sphase) == 7) { turns++; if (burst) burst--; else if (!mrn(200)) burst = 1 + mrn(40); t->mem_busy = burst || mrn(2); taken += t->mem_busy; } else t->mem_busy = 0; }
		if (o["rrst"]) {
			if (at > 0 && !--at) { // now
				if (rphase != 0) prefix(); seqw.clear(); t->reset = 1; rlen = rrn(2) ? 1 + rrn(40) : 100 + rrn(2900); nres[kind]++; since = 0; at = -1; inres += !B(asn) && B(rwn) && B(sel) < 4;
				t->sys = 0xFC; t->p2 = 0xFF; printf("reset %s at clock %ld, frame %ld, line %d, %ld clocks long\n", kind == 0 ? "in play" : kind == 1 ? "at the title" : "in the start-up", clk, fr, (int)B(video__DOT__v), rlen);
			} else if (rlen && !--rlen) t->reset = 0;
		}
		bool wa = !B(asn), wr_ok = B(rwn) && !B(rst) && B(sel) < 4, zr = !B(sound__DOT__rd_n) && !B(sound__DOT__mreq_n) && !B(rst); unsigned wadr = B(a) << 1 & 0x3FFFF, wd = B(din), za = B(sound__DOT__a), zd = B(sound__DOT__din);
		bool vt = t->vbl_tick;
		if (pnext && !--pnext) { t->pause = !t->pause; bool lp = t->pause && o["plong"] && fr > 600; pnext = lp ? o["plong"] * 754560 : 1 + rn((t->pause ? 2 : pgap) * 754560); if (lp) { printf("long pause at frame %ld, %ld pictures\n", fr, o["plong"]); o["plong"] = 0; } npause += t->pause; }
		if (anext && !--anext) { t->h_adj = rn(16); t->v_adj = rn(16); anext = 1 + rn(600000); nadj++; }
		if (o["edge"] && t->ce_pix) {
			bool hb = t->hblank, vb = t->vblank;
			if (!hb && !vb) { unsigned c = t->rgb; pre.push_back((c >> 12 & 0xF00) | (c >> 8 & 0xF0) | (c >> 4 & 15)); run++; }
			if (hb && !ohb && !vb) { ndot[run]++; run = 0; nlin++; }
			if (vb && !ovb) { if (fr > 1) { nlines[nlin]++; } nlin = 0; run = 0; preL.swap(pre); pre.clear(); }
			ohb = hb; ovb = vb;
		}
		tick(); if (t->stopped) nstop++; else clk++;
		if (B(wr)) { int s = B(sel), a = (int)(B(a) & 0xFFFF) << 1;
			if (s >= 9) fprintf(lg, "%ld main %05x %04x\n", clk, (s << 16 | (a & 0xFFFF)), B(dout)); else if (s >= 5) when[s - 5][B(video__DOT__v)]++; }
		bool k = B(sound__DOT__mem_wr); if (k && !pk) { int a = B(sound__DOT__a);
			if (a == 0xF800) fprintf(lg, "%ld oki 0 %02x\n", clk, B(sound__DOT__dout)); if ((a & ~1) == 0xF810) fprintf(lg, "%ld ym %x %02x\n", clk, a & 1, B(sound__DOT__dout)); }
		pk = k;
		if (o["words"]) {
			if (wa && B(asn) && wr_ok && !B(rst)) { wmain++; if (wd != (unsigned)(rom[wadr] << 8 | rom[wadr + 1]) && wmbad++ < 10) printf("68000 wrong word at %05x: %04x\n", wadr, wd); }
			if (zr && B(sound__DOT__rd_n) && za < 0xF000 && !B(rst)) { wsnd++; if (zd != rom[0x40000 + za] && wsbad++ < 10) printf("Z80 wrong byte at %04x: %02x\n", za, zd); }
			if (B(o_ok)) { wsmp++; unsigned long long q = B(sq); unsigned at0 = 0x50000 + (B(o_addr) << 3); bool bad = 0; for (int i = 0; i < 8; i++) bad |= rom[at0 + i] != (q >> (8 * i) & 255); if (bad && wpbad++ < 10) printf("wrong samples at %05x\n", at0); }
		}
		if (o["rrst"] && B(wr) && B(sel) >= 9 && !B(rst)) { unsigned x = (unsigned)B(sel) << 16 | (B(a) << 1 & 0xFFFF); if (x != 0x90000 && x != 0x90020 && x != 0x90030) { if (rphase == 0 && since < 525) refw.push_back((long)x << 16 | B(dout)); else if (rphase) seqw.push_back((long)x << 16 | B(dout)); } }
		if (B(late)) { late++; lf = 1; }
		if (o["snd"] && !t->stopped && clk * 48000 / 45312000 > au_n) { au_n++; short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (t->ce_pix) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; if (o["sync"]) st[0][hp / PD]++; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; if (o["sync"]) st[1][vp / PD]++; }
			if (o["sync"]) {
				if (!t->hsync && phs) st[2][(clk - lhs) / PD]++;
				if (!t->vsync && pvs) st[3][(clk - lvs) / PD]++;
				if (phb && !t->hblank) st[4][(clk - lhs) / PD]++;
				if (pvb && !t->vblank) st[5][(clk - lvs) / PD / HT]++;
				if (t->hsync && !t->hblank || t->vsync && !t->vblank) st[6][1]++;
				phb = t->hblank; pvb = t->vblank;
			}
			phs = t->hsync; pvs = t->vsync;
			if (!t->hblank && !t->vblank) { unsigned c = t->rgb; img.push_back((c >> 12 & 0xF00) | (c >> 8 & 0xF0) | (c >> 4 & 15) | (t->odd ? 0x8000 : 0)); oddpix += t->odd; }
		}
		if (vt && !t->vbl_tick) lframes += lf, lf = 0;
		// the last dots leave the mixer some clocks after the blanking starts
		static int wait = 0; bool go = t->vbl_tick && !(o["rpause"] && t->stopped); if (go) wait = 13; else if (t->vbl_tick) img.clear();
		if (go) {
			fprintf(lg, "%ld frame %04lx 0\n", clk, fr);
			auto pair = [&](auto &hi, auto &lo, int n) { std::vector<unsigned char> q(n * 2); for (int i = 0; i < n; i++) { q[2 * i] = hi[i]; q[2 * i + 1] = lo[i]; } fwrite(q.data(), 1, q.size(), rm); };
			if (o["ram"] && fr % o["every"] == 0) {
				#define P(m, n) pair(B(video__DOT__##m##__DOT__hi__DOT__mem), B(video__DOT__##m##__DOT__lo__DOT__mem), n)
				P(ram_fga, 8192); P(ram_fgn, 8192); P(ram_bga, 8192); P(ram_bgn, 8192); P(ram_pal, 5120);
				std::vector<unsigned char> q(4096);
				#define S(k) for (int i = 0; i < 256; i++) { q[i * 16 + 2 * k] = B(video__DOT__words__BRA__##k##__KET____DOT__ram__DOT__hi__DOT__mem)[i]; q[i * 16 + 2 * k + 1] = B(video__DOT__words__BRA__##k##__KET____DOT__ram__DOT__lo__DOT__mem)[i]; }
				S(0) S(1) S(2) S(3) S(4) S(5) S(6) S(7)
				fwrite(q.data(), 1, 4096, rm); pair(B(ram_hi__DOT__mem), B(ram_lo__DOT__mem), 8192);
			}
		}
		if (wait && !--wait) {
			if (fr && !o["rpause"] && img.size() != W * H) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size());
			img.resize(W * H);
			if (o["edge"] && fr > 1) { bool same = preL.size() == img.size(); for (size_t i = 0; same && i < img.size(); i++) same = preL[i] == (img[i] & 0xFFF); (same ? esame : ediff)++; }
			if (o["pix"] && img != last) { fwrite(img.data(), 2, img.size(), rw); last = img; pics++; }
			if (o["rrst"]) {
				since++; size_t h = hash(img);
				if (rphase == 0) { if (since >= 500 && since < 560) titles.push_back(h); if (since == 560) { rphase = 1; since = 10000; } }
				if (rphase == 1) { // at the title: coin, start, play
					long k = since - 10000; t->sys = (k >= 5 && k < 11) ? 0xFD : (k >= 40 && k < 46) ? 0xF8 : 0xFC; t->p2 = (k > 100 && k % 50 < 12) ? 0xEF : 0xFF;
					if (k == 47) { int c = B(ram_hi__DOT__mem)[0x1C] << 8 | B(ram_lo__DOT__mem)[0x1C]; printf("frame %ld: started, credits left %d\n", fr, c); }
					if (k == 0) { goal = 60 + rrn(540); } if (k == goal) { kind = 0; at = 1 + rrn(754560); rphase = 2; }
				}
				else if (rphase == 2 || rphase == 4) {
					if (since == 600 && at < 0) { bool ok = 0; for (auto q : titles) ok |= q == h; bool w = prefix(); up[kind] += ok; printf("frame %ld: title %s, register writes %s (%zu)\n", fr, ok ? "yes" : "NO", w ? "the same" : "DIFFERENT", seqw.size());
						if (rphase == 2) { kind = 1; at = 1 + rrn(754560); rphase = 3; } else { cyc++; if (cyc >= o["cycles"]) stopall = 1; rphase = 1; since = 10000; } }
				}
				else if (rphase == 3) { if (since == 0 && at < 0) goal = 0; if (at < 0 && since == 1) goal = rrn(500); if (at < 0 && since >= 1 && since >= goal) { kind = 2; at = 1 + rrn(754560); rphase = 4; } }
			}
			img.clear();
			fprintf(ix, "%ld\n", pics - 1);
			if (o["log"]) {
				int c = B(ram_hi__DOT__mem)[0x1C] << 8 | B(ram_lo__DOT__mem)[0x1C], q = t->rootp->top__DOT__c0 << 16 | t->rootp->top__DOT__c1 << 8 | t->rootp->top__DOT__cs;
				if (c != cred) printf("frame %ld credits %d\n", fr, c); if (q != ins && o["log"] > 1) printf("frame %ld ports %06x\n", fr, q); cred = c; ins = q;
			}
			if (o["sync"] && fr % o["sync"] == 0) {
				const char *sn[] = {"line", "picture", "hsync", "vsync", "hsync to picture", "vsync to picture", "sync in picture"};
				printf("frame %ld h %ld v %ld:", fr, o["hadj"], o["vadj"]); for (int i = 0; i < 7; i++) { if (i < 6 || st[i].size()) printf(" %s", sn[i]); for (auto &q : st[i]) printf(" %ldx%ld", q.first, q.second); printf(";"); st[i].clear(); } printf("\n");
			}
			fr++;
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) {
				const std::string &n = i->second.first; long x = i->second.second;
				if (n.rfind("mem", 0) == 0) { long d = strtol(n.c_str() + 3, 0, 16) >> 1; B(ram_hi__DOT__mem)[d] = x >> 8; B(ram_lo__DOT__mem)[d] = x & 255; } else o[n] = x; }
			apply();
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %ld lines; lines not finished in time %ld in %ld frames; dots without a MAME rule %ld; SDRAM: %ld rules broken, %.1f refreshes per 64 ms", 45312.0 / hp, 45312000.0 / vp, vp / hp, late, lframes, oddpix, (long)T(chip__DOT__bad), (T(chip__DOT__refs) - refs0) * 2899968.0 / clk);
	if (o["load"]) printf(", %ld bytes loaded wrong", wrong);
	if (o["rpause"]) printf(", %ld pauses, %ld clocks stopped", npause, nstop);
	if (o["radj"]) printf(", %ld position changes", nadj);
	printf("\n");
	if (o["words"]) printf("  68000 program words %ld, wrong %ld; Z80 program bytes %ld, wrong %ld; sample reads %ld, wrong %ld\n", wmain, wmbad, wsnd, wsbad, wsmp, wpbad);
	if (o["rmem"]) printf("  SDRAM turns taken away %ld of %ld\n", taken, turns);
	if (o["rrst"]) printf("  resets in play %ld, title after it %ld; at the title %ld; in the start-up %ld, title after it %ld; during a 68000 program read %ld; register writes as at power on %ld, different %ld\n", nres[0], up[0], nres[1], nres[2], up[2], inres, pre_ok, pre_bad);
	if (o["edge"]) { printf("  read before the edge: pictures the same %ld, different %ld; dots per line", esame, ediff); for (auto &q : ndot) printf(" %ldx%ld", q.first, q.second); printf("; lines"); for (auto &q : nlines) printf(" %ldx%ld", q.first, q.second); printf("\n"); }
	const char *nm[] = {"sprites", "foreground", "background", "colours"};
	for (int i = 0; i < 4; i++) { long vis = 0, all = 0; for (auto &q : when[i]) { all += q.second; if (q.first >= 16 && q.first < 240) vis += q.second; } printf("  %s: %ld writes, %ld while the picture is shown\n", nm[i], all, vis); }
	fclose(au); fclose(lg); fclose(ix); pclose(rw); pclose(rm);
}
