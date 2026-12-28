// Runs the board and saves the same things as cap.lua.
// tb rom frames prefix [key=value]
//   mame=1    as MAME: 60 Hz, a blitter that takes no time, MAME's timer wiring, no turned picture
//   first= every=   which frames to save    script=file  lines "frame name value"
//             a name like p20F6 changes a byte of the work RAM
//   ram=1     save memory    pix=1  save the picture on the screen (.rgb) and, made from memory, (.ren)
//   log=f     writes to ports and sound     flip= pause= hadj= vadj=
//   pre=1     read the picture just before the edge of clk with ce_pix, not after it
//   pos=n     n changes of the picture position at random clocks
//   pauses=n  n pauses at random clocks from frame pfrom= on. whole=1: each lasts whole pictures, so the machine goes on
//             just as without them. All times and frame numbers leave the pauses out
//   coins=n   each coin button held n times for each of 0.02 to 2 s, from random clocks on. The credits are counted
//   seed=
//   watch=a   log who writes this address of the main processor
//   slog=n    from picture n on, log the writes to the blitter's slots too
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <algorithm>
#include <map>
#include <random>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
#define MEM(m) B(m##__DOT__mem)
typedef std::vector<unsigned char> bytes;

int main(int argc, char **argv)
{
	std::map<std::string,long> opt; opt["every"] = 1; opt["first"] = 1; opt["dsw1"] = 0xE0; opt["dsw2"] = 0x7F;
	std::multimap<long, std::pair<std::string,long>> script; FILE *log = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "log") log = fopen(v.c_str(), "w");
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	bytes rom(0xD200); FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f); if (n != rom.size()) { fprintf(stderr, "rom image is %zu bytes\n", n); return 2; }
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vtop; auto *r = t->rootp; const bool mame = opt["mame"];
	auto apply = [&]() {
		t->dsw1 = opt["dsw1"]; t->dsw2 = opt["dsw2"]; t->joy1 = opt["joy1"]; t->joy2 = opt["joy2"]; t->as_mame = mame; t->osd_flip = opt["flip"];
		t->pause = opt["pause"]; t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	auto run_script = [&](long fr) { auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) {
		const std::string &k = i->second.first; long v = i->second.second;
		if (k[0] == 'p' && k.size() == 5 && k != "pause") MEM(main_ram)[strtol(k.c_str() + 1, 0, 16) - 0x2000] = v; else opt[k] = v; } apply(); };
	run_script(0); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	t->clk = 0; t->eval(); while (!B(vbl_start)) tick(); tick();     // the machine starts where a picture ends, as in MAME
	t->reset = 0;
	auto dump = [&]() {
		bytes d(0x23001);
		for (int i = 0; i < 0x2000; i++) d[i] = MEM(main_ram)[i];
		for (int i = 0; i < 0x1000; i++) d[0x2000 + i] = MEM(slots)[i];
		for (int i = 0; i < 0x10000; i++) { d[0x3000 + i] = MEM(layer1)[i]; d[0x13000 + i] = MEM(layer0)[i]; }
		d[0x23000] = B(flags); return d;
	};
	auto save = [&](long fr, const char *e, const bytes &d) { char nm[600]; snprintf(nm, sizeof nm, "%s_%05ld.%s", prefix.c_str(), fr, e); FILE *o = fopen(nm, "wb"); if (!o) { perror(nm); exit(2); } fwrite(d.data(), 1, d.size(), o); fclose(o); };
	auto render = [&](const bytes &d) {
		bytes o; const unsigned char *l = &d[d[0x23000] & 16 ? 0x3000 : 0x13000];
		for (int i = 16 * 256; i < 240 * 256; i++) { int p = l[i], c = (rom[0xD000 + p] & 15) | (rom[0xD100 + p] & 15) << 4; o.push_back((c >> 2 & 7) * 36); o.push_back((c & 3) * 85); o.push_back((c >> 5) * 36); }
		return o;
	};
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	const double hz = 6e6 * DOT; double next_au = 0;
	std::mt19937_64 rnd(opt["seed"] + 1); auto R = [&](long a, long b) { return a + (long)(rnd() % (b - a + 1)); };
	int trail[64] = {}, tn = 0, fetched = 0;
	const long PIC = 384L * 262 * DOT; long real = 0, idle = 0;
	// sync pulses, in clocks and lines of the machine
	long hw = 0, hw_min = 1 << 30, hw_max = 0, hn = 0, vw = 0, vw_min = 1 << 30, vw_max = 0, vn = 0, hp_min = 1 << 30, hp_max = 0, hper = 0, vlines = 0, vl_min = 1 << 30, vl_max = 0; bool shs = false, svs = false;
	long pos_left = opt["pos"], pos_at = R(0, PIC), pos_n = 0;
	long pz_left = opt["pauses"], pz_from = opt["pfrom"] * PIC, pz_end = 0, pz_n = 0, pz_len = 0, pz_writes = 0; long pz_at = pz_from + R(0, 2 * PIC); bool pz = false;
	struct press { int bit; double sec; }; std::vector<press> pr; size_t pi = 0; long pr_at = 0; bool pr_on = false; int cred = 0; std::map<std::pair<int,double>, std::pair<int,int>> got;
	if (opt["coins"]) { for (int b : {8, 9}) for (double d : {.02, .03, .05, .1, .2, .5, 1., 2.}) for (int i = 0; i < opt["coins"]; i++) pr.push_back({b, d}); std::shuffle(pr.begin(), pr.end(), rnd); pr_at = 6 * 60 * PIC; }
	auto credits = [&]() { return MEM(main_ram)[0x96] * 10 + MEM(main_ram)[0x97]; };
	bytes img; long fr = 0, clk = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, w = 0, width = 0, lines = 0, height = 0; bool pvb = true, phs = false, pvs = false, phb = true;
	long first = opt["first"], every = opt["every"], shown = 0, due = 0, busy = 0, busy_f = 0, busy_max = 0, busy_at = 0, again = 0, blits = 0;
	while (shown < frames) {
		if (pos_left && real >= pos_at) { opt["hadj"] = R(0, 15); opt["vadj"] = R(0, 15); apply(); pos_left--; pos_n++; pos_at = real + R(1, 2 * PIC); }
		if (pz && real >= pz_end) { pz = false; opt["pause"] = 0; apply(); pz_at = real + R(PIC / 2, 25 * PIC); }
		else if (!pz && pz_left && real >= pz_at) { pz = true; opt["pause"] = 1; apply(); pz_left--; pz_n++; long n = opt["whole"] ? R(1, 4) * PIC : R(1, 4 * PIC); if (!opt["whole"] && pz_n % 5 == 0) n = R(1, 40); pz_len += n; pz_end = real + n; }
		if (pi < pr.size() && real >= pr_at) {
			if (!pr_on) { cred = credits(); opt["joy1"] = 1 << pr[pi].bit; apply(); pr_on = true; pr_at = real + (long)(pr[pi].sec * hz); }
			else if (opt["joy1"]) { opt["joy1"] = 0; apply(); pr_at = real + R(30, 45) * PIC; }
			else { auto &g = got[{pr[pi].bit, pr[pi].sec}]; g.first++; g.second += credits() - cred; pr_on = false; pi++; if (pi == pr.size()) frames = shown + 1;
				MEM(main_ram)[0x96] = 0; MEM(main_ram)[0x97] = 0; }
		}
		bool running = B(run); if (!running) { idle++; pz_writes += B(mwr) || B(swr); }
		bool ce = t->ce_pix, vbl = B(vbl_start) && running, st = B(stall);
		struct { int rgb; bool hblank, vblank, hsync, vsync; } o = {(int)t->rgb, (bool)t->hblank, (bool)t->vblank, (bool)t->hsync, (bool)t->vsync};
		if (log && B(mwr) && (B(ma) >> 4) == 0x7F) fprintf(log, "%.6f m%03X %02X\n", clk / hz, (int)B(ma), (int)B(mdo));
		if (log && opt["slog"] && fr >= opt["slog"] && B(mwr) && (B(ma) >> 12) == 1) fprintf(log, "%.6f w%03X %02X\n", clk / hz, (int)B(ma), (int)B(mdo));
		if (log && opt["watch"] && B(mwr) && B(ma) == opt["watch"]) fprintf(log, "%.6f W%04X %02X after %04X, picture %ld\n", clk / hz, (int)B(ma), (int)B(mdo), fetched, fr);
		if (log && opt["watch"] && B(cen_e) && B(ma) >= 0x8000) { trail[tn++ & 63] = B(ma); fetched = B(ma); }
		if (log && opt["watch"] && B(mwr) && B(ma) == opt["watch"]) { for (int i = 0; i < 64; i++) fprintf(log, " %04X", trail[(tn + i) & 63]); fprintf(log, "\n"); }
		if (log && B(swr)) { int a = B(sa) & 0xFFFF; if (a >= 0x4000) fprintf(log, "%.6f s%04X %02X\n", clk / hz, a, (int)B(sdo)); }
		if (B(blit_start)) { blits++; again += B(blit_busy); }
		if (B(blit_busy)) { busy++; busy_f++; }
		if (vbl) {
			fr++; if (busy_f > busy_max) { busy_max = busy_f; busy_at = fr; } 
			if (log) fprintf(log, "%.6f frame %ld busy %ld\n", (clk + 1) / hz, fr, busy_f);
			busy_f = 0;
			if (fr >= first && (fr - first) % every == 0) {
				due = fr; bytes d = dump();
				if (opt["ram"]) save(fr, "ram", d);
				if (opt["pix"]) save(fr, "ren", render(d));
			}
			run_script(fr);
		}
		tick(); if (!st) real++; clk = real - idle;
		if (!opt["pre"]) o = {(int)t->rgb, (bool)t->hblank, (bool)t->vblank, (bool)t->hsync, (bool)t->vsync};
		if (!st) {      // every clock
			hper++; bool a = t->hsync, b = t->vsync;
			if (a && !shs) { if (hn++ > 1) { hp_min = std::min(hp_min, hper); hp_max = std::max(hp_max, hper); } hper = 0; hw = 0; if (b) {} vlines++; }
			if (a) hw++; else if (shs && hn > 1) { hw_min = std::min(hw_min, hw); hw_max = std::max(hw_max, hw); }
			if (b && !svs) { if (vn++ > 0) { vl_min = std::min(vl_min, vlines); vl_max = std::max(vl_max, vlines); } vlines = 0; vw = 0; }
			if (b) vw++; else if (svs) { vw_min = std::min(vw_min, vw); vw_max = std::max(vw_max, vw); }
			shs = a; svs = b;
		}
		if (real / hz >= next_au) { short s = (short)t->audio; fwrite(&s, 2, 1, au); next_au += 1 / 48000.0; }
		if (!ce) continue;
		if (o.hsync && !phs) { hp = real - lhs; lhs = real; }
		if (o.vsync && !pvs) { vp = real - lvs; lvs = real; }
		if (!o.hblank && !o.vblank) { img.push_back(o.rgb >> 16); img.push_back(o.rgb >> 8); img.push_back(o.rgb); w++; }
		if (o.hblank && !phb && !o.vblank) { width = w; w = 0; lines++; }
		if (o.vblank && !pvb) {
			shown = fr; height = lines; if (due) { if (opt["pix"]) save(due, "rgb", img); due = 0; }
			img.clear(); w = 0; lines = 0;
		}
		phs = o.hsync; pvs = o.vsync; pvb = o.vblank; phb = o.hblank;
	}
	fclose(au); if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, %ld x %ld, %ld blits, %ld started while busy, busy %.2f ms a frame, at most %.2f in frame %ld\n", hz / 1000 / hp, hz / vp, width, height, blits, again, busy / hz * 1000 / fr, busy_max / hz * 1000, busy_at);
	printf("sync: %ld line pulses of %ld to %ld clocks, period %ld to %ld; %ld picture pulses of %ld to %ld clocks, %ld to %ld lines apart; a dot is %d clocks\n", hn, hw_min, hw_max, hp_min, hp_max, vn, vw_min, vw_max, vl_min, vl_max, DOT);
	if (opt["pos"]) printf("position changes %ld\n", pos_n);
	if (opt["pauses"]) printf("pauses %ld, %.2f s in all, processor writes while paused %ld\n", pz_n, pz_len / hz, pz_writes);
	for (auto &g : got) printf("coin %d held %.2f s: %d times, %d credits\n", g.first.first - 7, g.first.second, g.second.first, g.second.second);
	return 0;
}
