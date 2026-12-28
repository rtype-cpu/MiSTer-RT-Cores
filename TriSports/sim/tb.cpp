// Runs the board. tb <rom image> <out folder> <fields> [key=value ...]
// dr=, ds=, dp= up to so many clocks later starts of memory accesses (program, sound, sprites), at random
// shots=every n fields (0 none), from=field, log=1, dsw=hex, wav=1, nv=file, script=file, prog=1, flip=1, ha=, va=, saveat=field, win=1 (see below), load=state, lgap=n (up to n clocks more between two bytes of the loading)
// ctl=1: the buttons of the script go through controls.sv; coins=seed: 60 presses of each coin button (coin 1, coin 2, service) at random moments, 0.02 to 2 s, in real
// time, also while paused (play=1: during a game, the credits are left alone and only the books judged); every change of the credits and the coin books is added up. resets=seed: resets at random. longpause=field: one pause of 12 s
// script lines: <seconds> <in0 bits pressed, hex> <x> <y> [switches hex]   (trackball position in counts, reached one step per line)
#include "Vsimtop.h"
#include "Vsimtop___024root.h"
#include "verilated.h"
#include "verilated_save.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <sys/stat.h>
using namespace std;
typedef unsigned char u8;
int main(int argc, char **argv) {
	map<string,string> o; for (int i = 4; i < argc; i++) { string s = argv[i]; size_t e = s.find('='); o[s.substr(0,e)] = s.substr(e+1); }
	auto num = [&](const char *k, long d, int b = 10) { return o.count(k) ? strtol(o[k].c_str(), 0, b) : d; };
	string out = argv[2]; mkdir(out.c_str(), 0777); int fields = atoi(argv[3]);
	vector<u8> rom(0x108000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { puts("rom?"); return 1; } fclose(f);
	struct Ev { double t; unsigned b; int x, y, d; }; vector<Ev> ev;
	if (o.count("script")) { f = fopen(o["script"].c_str(), "r"); if (!f) { puts("script?"); return 1; } char l[200]; Ev e; while (fgets(l, 200, f)) { e.d = -1; if (l[0] != '#' && sscanf(l, "%lf %x %d %d %x", &e.t, &e.b, &e.x, &e.y, &e.d) >= 4) ev.push_back(e); } fclose(f); }
	auto *t = new Vsimtop;
	unsigned long nclk = 0; auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); nclk++; };
	auto opts = [&] { t->pause = 0; t->progressive = num("prog", 0); t->flip = num("flip", 0); t->shorter = num("shorter", 0); t->h_adj = num("ha", 0) & 15; t->v_adj = num("va", 0) & 15; t->dly_rom = num("dr", 0); t->dly_snd = num("ds", 0); t->dly_spr = num("dp", 0); };
	t->reset = 1; t->init = 1; opts(); t->dsw = num("dsw", 0xff, 16); t->in0 = 0xffff; t->slow = num("slow", 0);
	for (int i = 0; i < 20; i++) clk(); t->init = 0; while (!t->sd_ready) clk();
	long lgap = num("lgap", 0);
	for (unsigned i = 0; i < rom.size(); i++) { t->ld_wr = 1; t->ld_a = i; t->ld_d = rom[i]; clk(); t->ld_wr = 0; clk(); while (t->ld_busy) clk(); for (long g = lgap ? rand() % (lgap + 1) : 0; g > 0; g--) clk(); } t->ld_wr = 0;
#ifdef SDRCHIP
	{	// what the chip holds after the loading, against the ROM file
		for (int i = 0; i < 50; i++) clk(); auto &cm = t->rootp->simtop__DOT__sdr__DOT__chip__DOT__mem; long bad = 0, nn = 0;
		for (int i = 0; i < 0xE8000; i += 2) { int b = i < 0x40000 ? 0 : i < 0xC0000 ? 1 : 2, o = i - (b == 0 ? 0 : b == 1 ? 0x40000 : 0xC0000); long ix = (long)b << 22 | (o >> 1); nn++; bad += cm[ix] != (rom[i] << 8 | rom[i + 1]); }
		printf("loaded: %ld words compared, %ld wrong\n", nn, bad); }
#endif
	if (o.count("nv")) { f = fopen(o["nv"].c_str(), "rb"); if (f) { vector<u8> b(16384); if (fread(b.data(), 1, 16384, f) == 16384) for (int i = 0; i < 16384; i++) { t->nv_we = 1; t->nv_a = i; t->nv_d = b[i]; clk(); } fclose(f); } t->nv_we = 0; }
	for (int i = 0; i < 100; i++) clk();
	// the reset ends at one fixed place of the two fields, whatever the loading took: MAME gets its inputs for this place (phase=clocks later)
	while ((nclk + 1344000 * 4 - 1091505 - num("phase", 0)) % 1344000) clk();
	t->reset = 0;
	FILE *lg = num("log", 0) ? fopen((out + "/log.txt").c_str(), "w") : 0, *wv = num("wav", 0) ? fopen((out + "/audio.raw").c_str(), "wb") : 0;
	long trn = num("trace", 0); double trf = num("tracems", 0) / 1e3; FILE *tr = trn ? fopen((out + "/trace.txt").c_str(), "w") : 0;
	unsigned sj = 0; int x = 0, y = 0, fr = 0, bx = 0, by = 0, tx = 0, ty = 0; bool vbo = 0, hbo = 1; size_t ei = 0; unsigned long n = 0, polls = 0, waits[16] = {0}, lastpoll = 0, gap = 0; double gapt = 0; int resets = 0;
	int shots = num("shots", 60), from = num("from", 0); vector<u8> img(512*240*3); int fld = 0;
	if (o.count("load")) { VerilatedRestore r; r.open(o["load"].c_str()); r >> *t; uint32_t q[8]; uint64_t m; for (auto &e : q) r >> e; r >> m; fr = q[0]; x = q[1]; y = q[2]; vbo = q[3]; hbo = q[4]; bx = q[5]; by = q[6]; n = m; r.close(); opts(); if (o.count("dsw")) t->dsw = num("dsw", 0xff, 16); tx = bx; ty = by; }
	long win = num("win", 0); auto inwin = [](double s) { double p = fmod(s - 0.005197 + 0.0336, 0.0336); return p > 0.001 && p < 0.012; };
	long savef = num("saveat", -1);
	// pauses=seed: Pause pressed and released at random moments. Time (n), fields and inputs then only count what the board does, so the
	// logs and pictures must be the same as without (plong=n: n times as long). Every start and stop is written with its place on the screen
	unsigned rnd = num("pauses", 0); bool pz = rnd != 0, runs = 1; long pt = 0, nr = 0; int np = 0; map<string,int> place;
	auto rr = [&](int k) { rnd = rnd * 1103515245u + 12345u; return (int)((rnd >> 8) % k); };
	// coins: the book of slot 1 and 2 and the credits as the program keeps them
	auto &lo = t->rootp->simtop__DOT__board__DOT__ram_lo__DOT__mem; auto mem = [&](int a) { return (int)lo[(a & 0x3fff) >> 1]; };
	bool ctl = num("ctl", 0) || o.count("coins"); t->ctl = ctl; unsigned cr = num("coins", 0), rs = num("resets", 0); bool cz = cr, rz = rs; unsigned long rt = 0, rnext = 60000000; int nres = 0;
	auto cc = [&](unsigned &r, int k) { r = r * 1103515245u + 12345u; return (int)((r >> 8) % k); };
	struct Cb { unsigned long at; bool down; int n, inpause; } cb[3] = {}; unsigned cj = 0; double smin = 9, smax = 0; long given = 0; int lastc = -1, book[3] = {0}, lb[3] = {-1, -1, -1}; bool play = num("play", 0);
	int want = num("presses", 60); long cbeg = num("coinfrom", 200); for (auto &c : cb) c.at = cbeg * 672000 + cc(cr, 40000000);
	auto coin = [&] {
		for (int i = 0; i < 3; i++) { auto &c = cb[i]; if (rt >= c.at && (c.down || c.n < want)) {
			if (!c.down) { double s = 0.02 * pow(100, cc(cr, 1000) / 999.0); if (s < smin) smin = s; if (s > smax) smax = s; c.at = rt + s * 40e6; c.n++; c.inpause += !t->running; } else c.at = rt + 2000000 + cc(cr, 40000000);
			c.down = !c.down; cj ^= 64 << i; } }
		if (rt % 4096 == 0) { int m = mem(0x74d); if (lastc >= 0 && m > lastc) given += m - lastc; lastc = m; if (m >= 7 && !play && !t->dbg_as) { lo[(0x74d & 0x3fff) >> 1] = 1; lastc = 1; }
			for (int i = 0; i < 3; i++) { int b = mem(0x743 + 4 * (i & 1)); if (i == 2) break; if (lb[i] >= 0) book[i] += (b - lb[i]) & 255; lb[i] = b; } }
	};
	long lpf = num("longpause", -1), lp = 0;
	while (fr < fields) {
		rt++;
		if (cz) coin();
		if (rz && rt >= rnext) { if (t->reset) { t->reset = 0; rnext = rt + 2000000 + cc(rs, 40000000); } else { t->reset = 1; nres++; rnext = rt + 1 + cc(rs, cc(rs, 3) ? 200000 : 40); } }
		if (lpf >= 0 && fr >= lpf) { t->pause = 1; if (!t->running) { lp++; clk(); if (lp == 480000000) { t->pause = 0; lpf = -1; while (!t->running) clk(); } continue; } }
		if (pz) {
			if (--pt < 0) { t->pause = !t->pause; np += t->pause; pt = t->pause ? 1 + rr(rr(3) ? 4000000 * num("plong", 1) : 60000) : 1 + rr(rr(3) ? 20000000 : 1500000); }
			if (t->running != runs) { runs = t->running; char b[99]; sprintf(b, "%s v %d h %d.%d", runs ? "on " : "off", t->dbg_v, t->dbg_h, t->dbg_cd); place[b]++; }
			if (!runs) { nr++; t->joy = sj | cj; t->ball_x = t->ball_y = 0; clk(); continue; }
		}
		if (fr == savef) { savef = -1; VerilatedSave w; w.open((out + "/state.bin").c_str()); w << *t; uint32_t q[8] = {(uint32_t)fr, (uint32_t)x, (uint32_t)y, vbo, hbo, (uint32_t)bx, (uint32_t)by, 0}; uint64_t m = n; for (auto &e : q) w << e; w << m; w.close(); }
		while (ei < ev.size() && n / 40e6 >= ev[ei].t) { t->in0 = ~ev[ei].b; { unsigned q = ev[ei].b; sj = (q & 3) << 6 | (q & 0x40) << 2 | (q & 0x10) << 5 | (q & 0x3000) >> 8; } tx = ev[ei].x; ty = ev[ei].y; if (ev[ei].d >= 0) t->dsw = ev[ei].d; ei++; }
		t->joy = sj | cj;
		t->ball_x = t->ball_y = 0;
		// win=1: the ball only moves while both this and MAME are in the field that starts alike (MAME's fields have 262 and 263 lines, not 262.5 each)
		if (t->line && (!win || inwin(n / 40e6))) { if (tx != bx) { t->ball_x = 1; t->ball_l = tx < bx; bx += tx < bx ? -1 : 1; } if (ty != by) { t->ball_y = 1; t->ball_d = ty < by; by += ty < by ? -1 : 1; } }
		clk(); n++;
		if (t->dbg_as) {
			// the count of all coins, taken down again by the program: only the steps up, two coins seen in one look are one step of 2
			if (cz && !t->dbg_rw && (t->dbg_a & 0x1ffffe) == 0x100768) { static int o9 = -1; int v = t->dbg_d & 255; if (t->dbg_lds) { int st = o9 < 0 ? 0 : (v - o9) & 255; if (rt > (unsigned long)(cbeg - 5) * 672000 && st) { if (st < 4) book[2] += st; if (st > 1 && st < 128) printf("all coins at %.4f s: %d to %d\n", n / 40e6, o9, v); } o9 = v; } }
			unsigned a = t->dbg_a & 0x1fffff;
			if (tr && n / 40e6 >= trf && trn-- > 0) fprintf(tr, "%.7f %06x %c %04x %d\n", n / 40e6, t->dbg_a, t->dbg_rw ? 'r' : 'w', t->dbg_d, t->dbg_w);
			if (!(t->dbg_a >> 23)) { int c = a >> 17; waits[c] += t->dbg_w > (t->dbg_rw ? 3 : 4) && c != 12; if (c == 4) { if (lg && lastpoll && n - lastpoll > 140000) fprintf(lg, "%.6f GAP %.2f\n", n / 40e6, (n - lastpoll) / 40e3); if (lastpoll && n - lastpoll > gap) { gap = n - lastpoll; gapt = n / 40e6; } lastpoll = n; polls++; } }
			if (a == 0 && t->dbg_rw) { resets++; if (lg) fprintf(lg, "%.6f RESET\n", n / 40e6); }
			if (lg && !t->dbg_rw && a == 0x101278) fprintf(lg, "%.6f T %04x\n", n / 40e6, t->dbg_d);
			if (lg && !t->dbg_rw && a == 0x10096a) fprintf(lg, "%.6f CHECK %04x\n", n / 40e6, t->dbg_d);
		}
		if (lg && t->dbg_snd) fprintf(lg, "%.6f S %04x\n", n / 40e6, t->dbg_ctl);
		if (wv && n % 1000 == 0) { short s = t->audio; fwrite(&s, 2, 1, wv); }
		if (t->ce_pix) {
			if (!t->vblank && !t->hblank) { if (x < 512 && y < 240) { u8 *p = &img[(y*512+x)*3]; p[0] = t->r; p[1] = t->g; p[2] = t->b; } x++; fld = t->field; }
			if (t->hblank && !hbo) { if (!t->vblank && x != 512) printf("line of %d\n", x); x = 0; if (!t->vblank) y++; }
			if (t->vblank && !vbo) {
				if (shots && fr >= from && fr % shots == 0) { char b[300]; sprintf(b, "%s/f%05d_%d.ppm", out.c_str(), fr, fld); FILE *p = fopen(b, "wb"); fprintf(p, "P6\n512 240\n255\n"); fwrite(img.data(), 1, img.size(), p); fclose(p); }
				if (y != 240 && fr) printf("field %d: %d lines\n", fr, y);
				fr++; y = 0; x = 0;
			}
			hbo = t->hblank; vbo = t->vblank;
		}
	}
	if (lg) fclose(lg); if (wv) fclose(wv); if (tr) fclose(tr);
	vector<u8> nb(16384); t->pause = 1; for (int i = 0; i < 16384; i++) { t->nv_a = i; clk(); clk(); nb[i] = t->nv_q; } f = fopen((out + "/nv.bin").c_str(), "wb"); fwrite(nb.data(), 1, 16384, f); fclose(f);
	printf("%d fields, %.3f s; memory errors %u, sound late %u, longest program access %d, sprite rows late %d, resets %d, longest time without a trackball read %.2f ms at %.2f s\n", fr, n / 40e6, t->errors, t->snd_late, t->rom_max, t->spr_drop, resets, gap / 40e3, gapt);
	if (pz) { printf("%d pauses, %.1f s paused\n", np, nr / 40e6); for (auto &e : place) printf("  %s: %d times\n", e.first.c_str(), e.second); }
	if (cz) { printf("presses %d %d %d (%.3f to %.3f s), begun in a pause %d %d %d; books of coin 1 and 2: %d %d, of all three %d, credits given %ld\n", cb[0].n, cb[1].n, cb[2].n, smin, smax, cb[0].inpause, cb[1].inpause, cb[2].inpause, book[0], book[1], book[2], given);
		puts(book[0] == cb[0].n && book[1] == cb[1].n && book[2] == cb[0].n + cb[1].n + cb[2].n && (play || given == book[2]) ? "COINS PASS" : "COINS FAIL"); }
	if (rz) printf("%d resets, program words that end while the processor is held in reset %u (%u not the ROM's, never used), sprite words %u, wrong %u\n", nres, t->crst, t->crbad, t->pw, t->pbad);
	if (lp) printf("one pause of %.2f s, resets of the processor after the start: %d\n", lp / 40e6, resets - 1);
	printf("68000: %u program words, %u wrong; 6809: %u program bytes, %u wrong, longest wait %u clocks:", t->cw, t->cbad, t->sw_, t->sbad, t->snd_max);
	for (int i = 0; i < 32; i++) { t->hist_i = i; t->eval(); if (t->hist_o) printf(" %d: %u", i, t->hist_o); } puts("");
	printf("accesses with waits: rom %lu ram %lu pal %lu spr %lu bg %lu\n", waits[0] + waits[1], waits[8], waits[9], waits[10], waits[11]); t->final(); return 0;
}
