// Runs the board and writes pictures, sound (s16le, 48 kHz) and register writes
// in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 p1 p2 sys, joy joy1 usejoy (MiSTer controls), hadj vadj pause reset flip fm_high, script=<file>
//   load=1: the ROMs go through the loader of the core and not straight into the memory
//   pix=0 or ram=0: do not save them
//   wr=1: writes to the picture memories in out_prefix.wr.gz, as mame_writes.lua does
//   sync=1: place and length of the syncs of every picture in out_prefix.syn
//   resets=<n> seed=<s> tail=<frames>: n resets at random moments, the first half while the game starts up. Every third one
//          first fills all ROM memories with noise and loads the ROMs again, with random pauses between the bytes.
//          The script then counts from the last reset. One line for each in out_prefix.rst
//   watch=1: a line of counts every 600 frames in out_prefix.watch; crc=1: checksum of every picture in out_prefix.crc
//   shorten=0..3, load=2: bytes as slowly as on MiSTer, with rests; load=1: as fast as the loader lets them
//   lock=<clocks>: the PLL locks that late (3000)
//   check=1: every sync pulse, the picture lines and the steadiness before ce_pix, result at the end
//   moves=<n>: H and V Position and Shorter Picture changed n times at random moments
//   pauses=<n>: from picture 420 on the pause button at random moments, one pause of 620 pictures; coins during some. needs usejoy=1
//   presses=<n>: from picture 150 on coin 1 or 2 held 0.02 to 2 s; work memory after each in out_prefix.coins. needs usejoy=1
// script lines: "frame name value"
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
// PD, HT, VT: size of the whole picture, given by build.sh
#define T(x) r->top__DOT__##x
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw1",0xFF},{"dsw2",0x7F},{"p1",0xFF},{"p2",0xFF},{"sys",0xFF},{"lead",16},{"pix",1},{"ram",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x230000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	for (int i = 0; i < 0x50000; i++) T(file)[i] = rom[i];
	long clk0 = 0; auto apply = [&]() { t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"]; t->flip = o["flip"]; t->fm_high = o["fm_high"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->shorten = o["shorten"]; if (!o["resets"]) t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	std::mt19937 rnl(o["seed"] + 77); auto RL = [&](long a, long b) { return a + (long)(rnl() % (unsigned long)(b - a + 1)); };
	apply(); t->reset = 1; t->locked = 0; 
#ifdef S_LATELOCK
	for (int i = 0; i < 100; i++) tick();      // the model sets its own value at the first step
	T(chip__DOT__old_bl) = o["oldbl"] ? o["oldbl"] : 4;
#endif
	for (long i = 0; i < (o["lock"] ? o["lock"] : 3000); i++) tick(); t->locked = 1; long lc = 0; t->loading = 1;
	// the loader waits when rom_wait is on
	size_t n = o["load"] ? rom.size() : 0x50000;
	while (o["load"] && t->rom_wait) tick();
	for (size_t i = 0; i < n; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; if (o["load"]) do tick(); while (t->rom_wait);
		if (o["load"] == 2) { for (long g = RL(10, 40); g; g--) tick(); if (i % 4096 == 4095) for (long g = RL(3000, 60000); g; g--) tick(); while (t->rom_wait) tick(); } }
	t->rom_wr = 0; long wrong = 0;
	for (long i = 0; i < 20000; i++) tick();
	long wrongp = 0; for (long i = 0; i < 0x50000; i++) wrongp += (i < 0x30000 ? B(prg__DOT__mem)[i] : B(sound__DOT__prg__DOT__mem)[i - 0x30000]) != rom[i];
	for (long i = 0; i < 0x1E0000; i += 2) {
		long d = i;
		if (i < 0xA0000) d = (i & ~0x7FL) | ((i >> 2 & 15) << 3) | ((i >> 6 & 1) << 2) | (i & 3);     // a row of a sprite together
		unsigned short w = rom[0x50000 + i] | rom[0x50001 + i] << 8;
		if (o["load"]) wrong += T(chip__DOT__mem)[d >> 1] != w; else T(chip__DOT__mem)[d >> 1] = w;
	}
	t->loading = 0;
	// MAME starts at the vertical blanking. T80 needs some clocks to come out of the
	// reset, so it is let go "lead" clocks before, but does not see that first interrupt.
	do { tick(); } while (!B(vbl_tick));
	for (long i = 0; i < (long)HT * VT * PD - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i < o["lead"]; i++) { t->pause = B(irq_tick); tick(); }
	t->pause = B(irq_tick); tick(); t->pause = o["pause"];
	auto gz = [&](const char *e) { return popen(("gzip -1 > " + p + e).c_str(), "w"); };
	long refs0 = T(chip__DOT__refs);
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = gz(".raw.gz"), *rm = gz(".ram.gz");
	FILE *wr = o["wr"] ? gz(".wr.gz") : 0, *sy = o["sync"] ? fopen((p + ".syn").c_str(), "w") : 0;
	bool pw0 = 0, mw = 0, sh = 0, sv = 0, bh = 0, bv = 0; long px = 0, h0 = 0, hb0 = 0, v0 = 0, vb0 = 0, he = 0, ve = 0;
	long mn[6], mx[6], hits = 0, nh = 0; auto clr = [&]() { for (int i = 0; i < 6; i++) { mn[i] = 1L << 40; mx[i] = -1; } hits = nh = 0; }; clr();
	auto see = [&](int i, long d) { if (d < mn[i]) mn[i] = d; if (d > mx[i]) mx[i] = d; };
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, late = 0, late_ld = 0; bool phs = 0, pvs = 0, pw = 0, pb = 0, pa = 0, py = 0;
	FILE *rl = o["resets"] ? fopen((p + ".rst").c_str(), "w") : 0, *wa = o["watch"] ? fopen((p + ".watch").c_str(), "w") : 0, *cr = o["crc"] ? fopen((p + ".crc").c_str(), "w") : 0;
	std::mt19937 rnd(o["seed"] + 1); auto R = [&](long a, long b) { return a + (long)(rnd() % (unsigned long)(b - a + 1)); };
	const long FR = (long)HT * VT * PD; long nr = o["resets"], done = 0, base = 0, at = -1, left = 0, pos = -1, gap = 0, len = 0, from = 0; bool again = 0;
	auto plan = [&]() { if (done < nr) at = clk + (done < (nr + 1) / 2 ? R(FR / 20, 110 * FR) : R(220 * FR, 800 * FR)); else { at = -1; if (nr) frames = fr + (o["tail"] ? o["tail"] : 400); } };
	auto progs = [&]() { long b = 0; for (long i = 0; i < 0x50000; i++) b += (i < 0x30000 ? B(prg__DOT__mem)[i] : B(sound__DOT__prg__DOT__mem)[i - 0x30000]) != rom[i]; return b; };
	auto pictures = [&]() { long b = 0; for (long i = 0; i < 0x1E0000; i += 2) { long d = i < 0xA0000 ? (i & ~0x7FL) | ((i >> 2 & 15) << 3) | ((i >> 6 & 1) << 2) | (i & 3) : i;
		b += T(chip__DOT__mem)[d >> 1] != (rom[0x50000 + i] | rom[0x50001 + i] << 8); } return b; };
	auto counts = [&](FILE *f) { fprintf(f, "frame %ld clk %ld starts %u %u irqs %u taken %u lost %u longest wait %u cmds %u lost %u longest wait %u nmi %u taken %u rom reads %u wrong %u late %ld (loading: %ld) sdram %u\n", fr, clk, T(start_m), T(start_s), T(irqs), T(acks), T(lost_irq), T(max_irq),
		T(cmds), T(lost_cmd), T(max_cmd), T(nmi), T(nmi_ok), T(n_rd), T(bad_rd), late, late_ld, (unsigned)T(chip__DOT__bad)); fflush(f); };
	if (nr) plan();
	// the checks: a = lowest, b = highest
	struct MM { long a = 1L << 60, b = -1, n = 0; void see(long d) { if (d < a) a = d; if (d > b) b = d; n++; } };
	MM hl, hper, vl, vlines, dots, dlen, plines, cegap; long onpic = 0, unsteady = 0, ces = 0, cs0 = -1, hs0 = -1, ls = -1, lines = -1, de0 = 0, dn = 0, pl = -1, nmoves = 0, nused = 0, lastce = -1; bool phs2 = 0, pvs2 = 0, phb = 1, pvb = 1; int m0 = -1; unsigned pr = 0; bool pe = 0;
	std::map<long, long> dl; bool ck = o["check"];
	long mv = o["moves"] ? 0 : -1, pz = o["pauses"] ? 420 * FR : -1, pn = 0, pend = -1, co = o["presses"] ? 150 * FR : -1, cn = 0, cend = -1, csnap = -1, pcoin = -1, wrp = 0, pst = 0, pcl = 0, longest = 0, ncp = 0, pulses = 0; long ov = 0, ovc = 0; int an = 0, ax = 0, amax = 0; bool pw3 = 0, pps = 0, pcs = 0;
	FILE *cf = o["presses"] ? fopen((p + ".coins").c_str(), "wb") : 0;
	while (fr < frames) {
		if (at == clk) {      // reset now
			again = done % 3 == 2; len = R(1000, 3000000); from = clk - base; left = len; t->reset = 1;
			fprintf(rl, "reset %ld after %.3f frames, line %ld, %ld clocks%s; before: programs wrong %ld; ", done + 1, (double)from / FR, (clk % FR) / (HT * PD), len, again ? ", ROMs loaded again" : "", progs()); counts(rl);
			if (again) { t->loading = 1; pos = 0; gap = R(0, 1000);
				for (long i = 0; i < 0x30000; i++) B(prg__DOT__mem)[i] = rnd(); for (long i = 0; i < 0x20000; i++) B(sound__DOT__prg__DOT__mem)[i] = rnd(); for (long i = 0; i < 0x100000; i++) T(chip__DOT__mem)[i] = rnd(); }
		}
		else if (left) {
			if (pos >= 0) {       // the loader
				if (t->rom_wr) { t->rom_wr = 0; gap = R(0, 99) ? R(0, 4) : R(0, 300); }
				else if (gap) gap--;
				else if (pos == (long)rom.size()) { if (!t->rom_wait) { pos = -1; } }
				else if (!t->rom_wait) { t->rom_wr = 1; t->rom_addr = pos; t->rom_data = rom[pos]; pos++; }
			}
			else if (!--left) {
				t->loading = 0; t->reset = 0; done++; base = clk; for (auto k : {"p1", "p2", "sys"}) o[k] = 0xFF; apply();
				fprintf(rl, "  released, programs wrong %ld, picture words wrong %ld\n", progs(), pictures()); fflush(rl); plan();
			}
		}
		if (clk == mv && nmoves < o["moves"]) { o["hadj"] = R(0, 15); o["vadj"] = R(0, 15); o["shorten"] = R(0, 3); apply(); nmoves++; mv = clk + R(FR / 5, 2 * FR); }
		if (clk == pz) {        // press, 3 pictures long
			ov = 0x200; pend = clk + 3 * FR;
			if (!T(paused)) { pn++; long d = pn == 25 ? 620 * FR : R(4 * FR, 40 * FR); pz = clk + d; if (pn % 3 == 0) { pcoin = clk + R(FR / 2, d - FR / 2); } }
			else pz = pn < o["pauses"] ? clk + R(5 * FR, 40 * FR) : -1;
		}
		if (clk == pend) ov = 0;
		if (clk == pcoin) { ovc = 0x100; ncp++; pcoin = -1; cend = clk + R(FR, 10 * FR); }
		if (clk == co) { if (cn < o["presses"]) { long ms = cn % 4 == 0 ? R(20, 60) : cn % 4 == 1 ? R(60, 300) : cn % 4 == 2 ? R(300, 1000) : R(20, 2000); ovc = cn % 5 == 4 ? 0x400 : 0x100; cend = clk + ms * 48000; cn++; csnap = cend + 8 * FR; co = csnap + R(FR / 9, 3 * FR); } else frames = fr; }
		if (clk == cend) ovc = 0;
		if (clk == csnap) fwrite(&B(ram__DOT__mem)[0], 1, 8192, cf);
		if (o["pauses"] || o["presses"]) t->joy_0 = o["joy"] | ov | ovc;
		bool ce = t->ce_pix;
		tick(); clk++;
		if (B(io_wr) && !pw && (B(a) & 255) != 0) fprintf(lg, "%ld main %02x %02x\n", clk, B(a) & 255, B(dout));
		if (B(sound__DOT__wr_bank) && !pb) fprintf(lg, "%ld bank 00 %02x\n", clk, B(sound__DOT__dout));
		if (B(sound__DOT__wr_adp) && !pa) fprintf(lg, "%ld adp 00 %02x\n", clk, B(sound__DOT__dout));
		if (B(sound__DOT__wr_ym) && !py) fprintf(lg, "%ld ym %02x %02x\n", clk, B(sound__DOT__a) & 1, B(sound__DOT__dout));
		pw = B(io_wr); pb = B(sound__DOT__wr_bank); pa = B(sound__DOT__wr_adp); py = B(sound__DOT__wr_ym);
		if (ck) {
			unsigned now = t->rgb | t->hblank << 24 | t->vblank << 25 | t->hsync << 26 | t->vsync << 27;
			// ce was up in the clock before this edge: what arcade_video takes is pr. It must have stood still since the last one
			if (ce) { ces++; if (lastce >= 0) cegap.see(clk - lastce); lastce = clk; } else if (pe == 0 && clk > 2 && now != pr) unsteady++;
			pe = 0; pr = now;
			if (t->hsync && !phs2) { if (hs0 >= 0) hper.see(clk - hs0); hs0 = clk; if (lines >= 0) lines++; } if (!t->hsync && phs2 && hs0 >= 0) hl.see(clk - hs0);
			if (t->vsync && !pvs2) { if (lines >= 0) vlines.see(lines); lines = 0; cs0 = clk; } if (!t->vsync && pvs2 && cs0 >= 0) vl.see(clk - cs0);
			onpic += (t->hsync && !t->hblank && !t->vblank) || (t->vsync && !t->vblank);
			if (!t->vblank && pvb) pl = 0; if (t->vblank && !pvb && pl >= 0 && fr > 1) plines.see(pl);
			if (!t->hblank && phb) { de0 = clk; dn = 0; } if (ce && !phb) dn++;
			if (t->hblank && !phb) { if (de0) { dots.see(dn); dlen.see(clk - de0); dl[clk - de0]++; } if (pl >= 0 && !t->vblank) pl++; }
			phs2 = t->hsync; pvs2 = t->vsync; phb = t->hblank; pvb = t->vblank;
			int m = B(mode) | o["hadj"] << 4 | o["vadj"] << 8; if (m != m0) { nused++; m0 = m; }
		}
		if (o["pauses"] || o["presses"]) {
			bool ps = T(paused), w = B(mem_wr) || B(io_wr), c = (~T(cs) & 0xA0) != 0; int x = (short)t->audio;
			if (ps && pps) { wrp += w && !pw3; pcl++; if (clk - pst > 48000) { an = std::min(an, x); ax = std::max(ax, x); } else an = ax = x; amax = std::max(amax, ax - an); longest = std::max(longest, clk - pst); } else pst = clk;
			pulses += c && !pcs; pps = ps; pw3 = w; pcs = c;
		}
		late += B(late); if (t->loading) late_ld += B(late);
		if (wa) { static unsigned li = 0, lc = 0, sm = 0, ss = 0;      // each lost interrupt or command and each start at 0
			if (T(lost_irq) != li || T(lost_cmd) != lc || T(start_m) != sm || T(start_s) != ss) { fprintf(wa, "event frame %ld %s%s%s%s bank %02x address %04x\n", fr, T(lost_irq) != li ? "lost-irq " : "", T(lost_cmd) != lc ? "lost-cmd " : "", T(start_m) != sm ? "main-start " : "", T(start_s) != ss ? "sound-start " : "", B(bank), B(a)); }
			li = T(lost_irq); lc = T(lost_cmd); sm = T(start_m); ss = T(start_s); }
		if (wr) {
			bool m = B(mem_wr) && B(a) >= 0xC000 && B(a) < 0xE000; unsigned a = B(a);
			if (m && !mw || (B(io_wr) && !pw0 && (a & 255) == 1)) {
				unsigned short q[2] = {(unsigned short)(!m ? 0x4001 : a < 0xC800 ? B(pal_bank) << 11 | (a & 0x7FF) : a < 0xD000 ? 0x1000 | (a & 0x7FF) : (B(obj_sel) ? 0x3000 : 0x2000) | (a & 0xFFF)), B(dout)};
				unsigned long long c = clk; fwrite(&c, 8, 1, wr); fwrite(q, 2, 2, wr);
			}
			mw = m; pw0 = B(io_wr);
		}
		if (clk % 1000 == 0) { short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			if (sy) {     // 0 line, 1 hsync, 2 picture to hsync, 3 hsync to picture (pixels), 4 vsync, 5 picture to vsync (pixels)
				px++; hits += (t->hsync && !t->hblank) || (t->vsync && !t->vblank);
				if (t->hsync && !sh) { see(0, px - h0); see(2, px - hb0); h0 = px; nh++; } if (!t->hsync && sh) { see(1, px - h0); he = px; }
				if (t->hblank && !bh) hb0 = px; if (!t->hblank && bh) see(3, px - he);
				if (t->vblank && !bv) vb0 = px;
				if (t->vsync && !sv) { see(5, px - vb0); v0 = px; } if (!t->vsync && sv) { see(4, px - v0); ve = px; }
				if (!t->vblank && bv) { fprintf(sy, "%ld h %ld v %ld lines %ld", fr, o["hadj"], o["vadj"], nh); for (int i = 0; i < 6; i++) fprintf(sy, "  %ld-%ld", mn[i], mx[i]); fprintf(sy, "  after vsync %ld on the picture %ld\n", px - ve, hits); clr(); }
				sh = t->hsync; sv = t->vsync; bh = t->hblank; bv = t->vblank;
			}
			phs = t->hsync; pvs = t->vsync;
			if (!t->hblank && !t->vblank) { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); }
		}
		if (B(vbl_tick)) {
			if (fr && img.size() != 384 * 240 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
			img.resize(384 * 240 * 4);
			if (o["pix"] && img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			if (cr) { unsigned long long h = 1469598103934665603ULL; for (auto c : img) h = (h ^ c) * 1099511628211ULL; fprintf(cr, "%ld %ld %d %016llx\n", fr, base, (int)t->reset, h); }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %04lx 00\n", clk, fr);
			#define V(m, n) fwrite(&B(video__DOT__##m##__DOT__mem)[0], 1, n, rm)
			if (o["ram"]) { V(tile_lo, 2048); V(tile_hi, 2048); V(att_ram, 2048); V(obj_ram, 4096); V(pal_lo, 2048); V(pal_hi, 2048); fwrite(&B(ram__DOT__mem)[0], 1, 8192, rm); }
			fr++;
			if (wa && fr % 600 == 0) counts(wa);
			auto e = script.equal_range(nr ? (clk - base) / FR : fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %ld lines; lines not finished in time %ld; SDRAM: %ld rules broken, %.1f refreshes per 64 ms", 48000.0 / hp, 48000000.0 / vp, vp / hp, late, (long)T(chip__DOT__bad), (T(chip__DOT__refs) - refs0) * 3072000.0 / clk );
	if (o["load"]) printf(", loaded: program bytes %d wrong %ld, picture bytes %d, words wrong %ld", 0x50000, wrongp, 0x1E0000, wrong);
	printf("\n"); counts(stdout);
#ifdef S_LATELOCK
	printf("burst length left behind %d, ", (int)T(chip__DOT__old_bl));
#endif
	printf("groups of 4 words read from the SDRAM %u, wrong %u\n", T(n_sd), T(bad_sd));
	if (ck) {
		printf("syncs in clocks: line pulses %ld, %ld-%ld long, %ld-%ld apart; picture pulses %ld, %ld-%ld long, %ld-%ld lines apart; pulses on the picture %ld\n", hl.n, hl.a, hl.b, hper.a, hper.b, vl.n, vl.a, vl.b, vlines.a, vlines.b, onpic);
		printf("picture: %ld lines of %ld-%ld dots, %ld-%ld lines each;", dots.n, dots.a, dots.b, plines.a, plines.b); for (auto &d : dl) printf(" %ld lines %ld clocks;", d.second, d.first);
		printf(" dots taken %ld, %ld-%ld clocks apart, changes between two of them %ld; settings changed %ld times\n", ces, cegap.a, cegap.b, unsteady, nmoves);
	}
	if (o["pauses"] || o["presses"]) printf("pauses %ld, longest %.2f s, together %.1f s, writes while paused %ld, sound moves while paused %d; coin presses %ld (in a pause %ld), pulses seen by the board %ld\n", pn, longest / 48e6, pcl / 48e6, wrp, amax, cn + ncp, ncp, pulses);
	t->final(); if (cf) fclose(cf);
	if (rl) { fprintf(rl, "end: programs wrong %ld, picture words wrong %ld; ", progs(), pictures()); counts(rl); fclose(rl); } if (wa) fclose(wa); if (cr) fclose(cr);
	fclose(au); fclose(lg); fclose(ix); pclose(rw); pclose(rm); if (wr) pclose(wr); if (sy) fclose(sy);
}
