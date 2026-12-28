// Tests of picture position, pauses and coins on the timing of the core itself (59.64 Hz).
//  test rom <what>: pos out flip | rand out N seed | pause out N seed jobs pictures | sound out N seed pictures |
//  coin out presses game | hash out script pictures flip | pal out pictures...
#include "Vboard.h"
#include "Vboard___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <map>
#include <fstream>
#include <sstream>
#include <random>
#include <algorithm>
#include <cstdint>
#include <sys/wait.h>
#include <unistd.h>
#ifndef STEP
#define STEP 4
#endif
typedef uint64_t u64;
#define B(x) r->board__DOT__##x
#define MEM(m) r->board__DOT__##m##__DOT__mem
static Vboard *t; static Vboard___024root *r;
static const long DOT = 8 / STEP;            // clocks per dot
static const long CYF = 41920;               // processor clocks per picture
static long clk = 0, cyc = 0;                // clocks, and clocks in which the processor moved
static u64 fnv(u64 h, u64 v) { return (h ^ v) * 1099511628211ull; }
static bool c_ce, c_cen, nocpu = false, lastn = false, snd = false;
static void tick() {
	// a stopped processor only has to see a change of the interrupt
	bool cpu = (t->ce_pix && !nocpu && (B(run) || t->pause == 0 || B(nmi) != lastn)) || t->reset, sd = snd || t->reset; if (cpu) lastn = B(nmi);
#define P(c, on) r->__Vtrigprevexpr___TOP__##c##__0 = r->__Vtrigprevexpr___TOP__##c##__1 = !(on)
	P(clk, true); P(cpu_clk, cpu); P(snd_clk, sd);
	c_ce = t->ce_pix; c_cen = t->ce_pix && B(half) && B(run);
	t->clk = 1; t->cpu_clk = 1; t->snd_clk = 1; t->eval(); clk++;
	if (c_cen) cyc++;
}
static void boot(const char *p) {
	std::vector<unsigned char> rom(0x3040); FILE *f = fopen(p, "rb"); if (!f || fread(rom.data(), 1, 0x3040, f) != 0x3040) { perror(p); exit(2); } fclose(f);
	t = new Vboard; r = t->rootp; t->clk = t->cpu_clk = t->snd_clk = 0; t->eval();
	t->in9800 = 0x0c; t->reset = 1; t->replay = 0;
	for (int i = 0; i < 0x3040; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; for (int i = 0; i < 64; i++) tick();
	while (t->vblank) tick(); while (!t->vblank) tick();
	t->reset = 0; clk = cyc = 0;
}
// ---- inputs, by processor clock, so that a pause moves them along
struct In { long c; int port, v; }; static std::vector<In> ins; static size_t ip = 0;
static void setp(int p, int v) { if (p == 0x9800) t->in9800 = v; if (p == 0x9801) t->in9801 = v; if (p == 0x9802) t->in9802 = v; if (p == 0x9805) t->in9805 = v; if (p == 0x9806) t->in9806 = v; }
static void feed() { while (ip < ins.size() && ins[ip].c <= cyc) { setp(ins[ip].port, ins[ip].v); ip++; } }
static void script(int seed, long frames) {
	std::mt19937 R(seed); auto add = [&](double f, int p, int v) { ins.push_back({long(f * CYF), p, v}); };
	add(60, 0x9801, 1); add(68, 0x9801, 0); add(180, 0x9802, 8); add(188, 0x9802, 0);
	for (double f = 240; f < frames;) { int k[] = {0,1,2,1,2}; add(f, 0x9805, k[R() % 5]); f += 8 + R() % 52 + (R() % 1000) / 1000.; }
	std::vector<std::pair<double,int>> fire; for (double f = 240; f < frames; f += 10 + R() % 24 + (R() % 1000) / 1000.) { add(f, 0x9801, 4); add(f + 6, 0x9801, 0); }
	// new credit and start every 20 s, for when the game is over
	for (double f = 1300; f < frames; f += 1200) { add(f, 0x9801, 1); add(f + 4, 0x9801, 0); add(f + 60, 0x9802, 8); add(f + 68, 0x9802, 0); }
	std::stable_sort(ins.begin(), ins.end(), [](const In &a, const In &b) { return a.c < b.c; });
}
// ---- state
static u64 mem_hash() {
	u64 h = 1469598103934665603ull; for (int i = 0; i < 0x800; i++) h = fnv(h, MEM(ram)[i]); for (int i = 0; i < 0x2000; i++) h = fnv(h, MEM(bitmap)[i] | MEM(colours)[i] << 8);
	for (int i = 0; i < 64; i++) h = fnv(h, B(palette)[i]);
	return fnv(fnv(fnv(fnv(fnv(fnv(h, B(shift)), B(gfxctrl)), B(outputs)), B(sound1)), B(sound2)), B(sound3) | B(clatch) << 8 | B(platch) << 16);
}
struct Sync { long hs = -1, vs = -1, hf = -1, vf = -1, last = 0, nh = 0, nv = 0; bool ph = false, pv = false; std::map<long,long> hp, hw, vp, vw; long gap = 0;
	void step() { bool h = t->hsync, v = t->vsync;
		if (h && !ph) { if (hs >= 0) { hp[clk - hs]++; gap = std::max(gap, clk - hs); } hs = clk; nh++; } if (!h && ph && hs >= 0) hw[clk - hs]++;
		if (v && !pv) { if (vs >= 0) vp[clk - vs]++; vs = clk; nv++; } if (!v && pv && vs >= 0) vw[clk - vs]++;
		ph = h; pv = v; } };
static std::string ms(std::map<long,long> &m, double d) { std::string s; char b[60]; for (auto &x : m) { snprintf(b, 60, "%s%gx%ld", s.empty() ? "" : " ", x.first / d, x.second); s += b; } return s; }

static int pos(const char *out, int fl) {
	nocpu = true;
	FILE *f = fopen(out, "w"); fprintf(f, "h_option,v_option,flip,hsync_start_dot,hsync_width_dots,line_dots,front_porch_dots,back_porch_dots,hsync_dots_in_picture,vsync_start_line,vsync_width_dots,frame_dots,front_porch_lines,back_porch_lines,vsync_dots_in_picture,all_equal\n");
	for (int a = -8; a < 8; a++) for (int b = -8; b < 8; b++) {
		t->h_adj = a & 15; t->v_adj = b & 15; t->osd_flip = fl;
		auto frame = [&]() { bool p; do { p = t->vblank; feed(); tick(); } while (!(p && !t->vblank)); };    // first dot of the picture
		frame(); frame();
		long base = clk; Sync s; s.ph = t->hsync; s.pv = t->vsync; long hso = -1, vso = -1, inh = 0, inv = 0; long hsn = 0, bad = 0;
		// two pictures, counted from the first dot of the picture
		for (long i = 0; i < 2 * 83840 * DOT; i++) {
			bool h0 = s.ph, v0 = s.pv; s.step(); bool vis = !t->hblank && !t->vblank; if (i % DOT == 0) { inh += vis && t->hsync; inv += vis && t->vsync; }
			long d = i / DOT; if (t->hsync && !h0) { hsn++; if (hso < 0) hso = d % 320; else if (hso != d % 320) bad++; }
			if (t->vsync && !v0) { if (vso < 0) vso = d % 83840; else if (vso != d % 83840) bad++; }
			feed(); tick();
		}
		bool ok = !bad && hsn == 524 && s.hw.size() == 1 && s.hp.size() == 1 && s.vw.size() == 1 && s.vp.size() == 1;
		long w = s.hw.begin()->first / DOT, vw = s.vw.begin()->first / DOT;
		fprintf(f, "%d,%d,%d,%ld,%ld,%ld,%ld,%ld,%ld,%ld,%ld,%ld,%g,%g,%ld,%d\n", a, b, fl, hso, w, s.hp.begin()->first / DOT, hso - 256, 320 - hso - w, inh / 2, vso / 320 + 32 > 261 ? vso / 320 + 32 - 262 : vso / 320 + 32, vw, s.vp.begin()->first / DOT, (vso - 224 * 320) / 320., (83840 - vso - vw) / 320., inv / 2, ok);
	}
	fclose(f); return 0;
}
// one change of the options at a time, at any clock. The lines from the change to the next one are judged
static int rnd(const char *out, int n, int seed) {
	std::mt19937_64 R(seed); FILE *f = fopen(out, "w"); fprintf(f, "change,clock,dot,line,old_h,old_v,new_h,new_v,hsync_pulses_not_24_dots,widths,line_periods_not_320,longest_line_dots,shortest_line_dots,vsync_pulses_not_3_lines,vwidths_lines,frame_periods_lines\n");
	int h = 0, v = 0; Sync s; for (long i = 0; i < 2 * 83840 * DOT; i++) { feed(); tick(); s.step(); }
	for (int k = 0; k < n; k++) {
		int what = R() % 3, nh = h, nv = v; if (what != 1) while (nh == h) nh = int(R() % 16) - 8; if (what != 0) while (nv == v) nv = int(R() % 16) - 8;
		s.hp.clear(); s.hw.clear(); s.vp.clear(); s.vw.clear();
		int dh = B(timing__DOT__h), dv = B(timing__DOT__v); long at = clk; t->h_adj = nh & 15; t->v_adj = nv & 15;
		long len = 83840 * DOT * 5 / 2 + R() % (83840 * DOT); for (long i = 0; i < len; i++) { feed(); tick(); s.step(); }
		auto bad = [](std::map<long,long> &m, long good) { long c = 0; for (auto &x : m) if (x.first != good) c += x.second; return c; };
		std::map<long,long> w, vw, vp; for (auto &x : s.hw) if (x.first != 24 * DOT) w[x.first] = x.second;
		fprintf(f, "%d,%ld,%d,%d,%d,%d,%d,%d,%ld,%s,%ld,%g,%g,%ld,%s,%s\n", k, at, dh, dv, h, v, nh, nv, bad(s.hw, 24 * DOT), ms(w, DOT).c_str(), bad(s.hp, 320 * DOT), s.hp.rbegin()->first / double(DOT), s.hp.begin()->first / double(DOT), bad(s.vw, 960 * DOT), ms(s.vw, 320. * DOT).c_str(), ms(s.vp, 320. * DOT).c_str());
		h = nh; v = nv;
	}
	fclose(f); return 0;
}
// every picture of the processor's clock: hash of all bus activity and of the memories
struct Trace { std::vector<u64> bus, mem; std::vector<uint32_t> w, wc; std::vector<long> nmi; u64 h = 1; bool pw = false, pn = false; long next = 0;
	void step() {
		if (B(nmi) && !pn) nmi.push_back(cyc); pn = B(nmi);
		bool wl = B(wr_level); if (wl && !pw) { w.push_back(uint32_t(B(a)) << 8 | B(cpu_do)); wc.push_back(cyc); } pw = wl;
		if (c_cen) { h = fnv(h, u64(B(a)) | u64(B(cpu_do)) << 16 | u64(B(rd_level)) << 24 | u64(wl) << 25); if (cyc >= next) { bus.push_back(h); mem.push_back(mem_hash()); next += CYF; } } } };
static int pauses(const char *rom, const char *out, int n, int seed, int jobs, long frames) {
	script(seed, frames + 700); const long AFTER = 100;
	Trace ref; while (cyc < (frames + AFTER + 260) * CYF) { feed(); tick(); ref.step(); }
	fprintf(stderr, "reference %ld pictures, %zu writes\n", cyc / CYF, ref.w.size());
	delete t; ip = 0; boot(rom);
	std::mt19937_64 R(seed + 99); struct Pz { long c, len; }; std::vector<Pz> L;
	for (int i = 0; i < n; i++) { long c = (260 + R() % (frames - 260)) * CYF + R() % CYF; double s = i % 4 == 0 ? .001 + (R() % 1000) * 2e-5 : i % 4 == 1 ? .02 + (R() % 1000) * 2e-4 : .2 + (R() % 1000) * 2.8e-3; L.push_back({c, long(s * 5e6 * DOT)}); }
	std::sort(L.begin(), L.end(), [](Pz a, Pz b) { return a.c < b.c; });
	Trace cur; int run = 0; std::string base = out;
	for (int i = 0; i < n; i++) {
		while (cyc < L[i].c) { feed(); tick(); cur.step(); }
		int st; if (run >= jobs) { wait(&st); run--; }
		if (fork()) { run++; continue; }
		// ---- the paused run
		long c0 = cyc, w0 = cur.w.size(), nm0 = cur.nmi.size(), k0 = clk; int ph = B(timing__DOT__h), pv = B(timing__DOT__v); u64 m0 = 0, m1 = 0; std::string line;
		int pd[2]; if (pipe(pd)) exit(1);
		pid_t q = fork();
		if (!q) {
			close(pd[0]); Sync s; s.ph = t->hsync; s.pv = t->vsync; long frozen = 0, still = 0, nfr = 0, hs_in = 0, vs_in = 0; u64 pic = 1, last = 0; bool pvb = t->vblank; int seen = 0;
			t->pause = 1; long stop = -1, waited = 0, off = 0;
			for (long j = 0; j < L[i].len; j++) { long c = cyc; feed(); tick(); cur.step(); long a = s.nh, b = s.nv; s.step(); hs_in += s.nh - a; vs_in += s.nv - b; if (cyc != c) stop = j;
				if (!B(run) && ++off == 64) m0 = mem_hash();      // the last write is done by then
				if (c_ce) { if (!t->hblank && !t->vblank) pic = fnv(pic, t->rgb); if (t->vblank && !pvb) { if (++seen > 2) { nfr++; still += pic == last; } last = pic; pic = 1; } pvb = t->vblank; } }
			m1 = mem_hash(); if (!m0) m0 = m1; long c1 = cyc, nin = cur.nmi.size() - nm0; t->pause = 0; long kr = clk;
			while (cyc == c1) { feed(); tick(); cur.step(); s.step(); } waited = clk - kr;
			while (cyc < c0 + (AFTER + 1) * CYF) { feed(); tick(); cur.step(); s.step(); }
			// against the run that was never paused
			size_t e = w0; while (e < cur.w.size() && e < ref.w.size() && cur.w[e] == ref.w[e] && cur.wc[e] == ref.wc[e]) e++;
			size_t o = w0; while (o < cur.w.size() && o < ref.w.size() && cur.w[o] == ref.w[o]) o++;
			long fb = -1; for (size_t j = 0; j < cur.bus.size() && j < ref.bus.size(); j++) if (cur.bus[j] != ref.bus[j]) { fb = j; break; }
			char b[900]; snprintf(b, 900, "%d,%.3f,%d,%d,%.4f,%ld,%ld,%d,%ld,%ld,%ld,%ld,%.2f,%s,%s,%ld,%ld,%s,%s,%d,%s,%.3f,%s,%.3f", i, c0 / 2.5e6, ph, pv, L[i].len / (5e6 * DOT), nin, stop, m0 == m1, nfr, still, hs_in, vs_in, waited / (double)DOT, ms(s.hp, DOT).c_str(), ms(s.hw, DOT).c_str(), s.nh, s.nv, ms(s.vp, 320. * DOT).c_str(), ms(s.vw, 320. * DOT).c_str(),
				e >= cur.w.size(), e >= cur.w.size() ? "" : "no", e >= cur.w.size() ? -1. : (cur.wc[e] - c0) / 2.5e6, o >= cur.w.size() ? "all" : "part", o >= cur.w.size() ? -1. : (cur.wc[o] - c0) / 2.5e6);
			long nl = strlen(b); (void)!write(pd[1], &nl, 8); (void)!write(pd[1], b, nl); long nn = cur.nmi.size() - nm0; (void)!write(pd[1], &nn, 8); (void)!write(pd[1], cur.nmi.data() + nm0, nn * 8);
			u64 fin[3] = {cur.h, mem_hash(), cur.w.size()}; (void)!write(pd[1], fin, 24); _exit(0);
		}
		close(pd[1]); auto get = [&](void *p, long k) { char *c = (char *)p; while (k > 0) { long g = read(pd[0], c, k); if (g <= 0) _exit(3); c += g; k -= g; } };
		long nl, nn; get(&nl, 8); std::string b(nl, 0); get(&b[0], nl); get(&nn, 8); std::vector<long> N(nn); get(N.data(), nn * 8); u64 fin[3]; get(fin, 24); waitpid(q, &st, 0);
		// ---- never paused, but the interrupt comes at the same clocks of the processor as in the paused run
		t->replay = 1; size_t x = 0; while (cyc < c0 + (AFTER + 1) * CYF) { t->nmi_in = 0; if (x < N.size() && cyc >= N[x] && !B(nmi)) { t->nmi_in = 1; x++; } feed(); tick(); cur.step(); }
		bool same = cur.h == fin[0] && mem_hash() == fin[1] && cur.w.size() == fin[2];
		FILE *f = fopen((base + ".part" + std::to_string(i)).c_str(), "w"); fprintf(f, "%s,%d\n", b.c_str(), same); fclose(f); _exit(0);
	}
	int st; while (wait(&st) > 0); (void)rom;
	FILE *f = fopen(out, "w"); fprintf(f, "pause,at_s,dot,line,length_s,interrupts_raised_in_pause,last_cpu_clock_after_pause,memory_same_at_release,pictures_in_pause,of_these_standing_still,hsyncs_in_pause,vsyncs_in_pause,dots_until_cpu_runs,line_dots,hsync_dots,hsyncs,vsyncs,frame_lines,vsync_lines,equal_to_unpaused_run,x,first_difference_s_after_release,writes_same_order,first_different_write_s,equal_to_run_with_same_interrupts\n");
	for (int i = 0; i < n; i++) { std::string p = base + ".part" + std::to_string(i); std::ifstream g(p); std::string l; std::getline(g, l); fprintf(f, "%s\n", l.c_str()); unlink(p.c_str()); }
	fclose(f); return 0;
}
// presses.txt: "start_s length_s" of the coin button, from power-on. Prints the credits (7003, BCD) before and after
static int coin(const char *out, const char *pf, long game) {
	std::ifstream g(pf); std::vector<std::pair<double,double>> L; double a, b; while (g >> a >> b) L.push_back({a, b});
	if (game) { std::ifstream q("coin/game.txt"); double fr; std::string k; int v; while (q >> fr >> k >> v) ins.push_back({long(fr * CYF), (int)strtol(k.c_str(), 0, 16), v}); }
	FILE *f = fopen(out, "w"); fprintf(f, "press,start_s,length_s,credits_before,credits_after,given,state_7014,turned_on\n"); auto dec = [](int x) { return (x >> 4) * 10 + (x & 15); };
	const double HZ = 40e6 / STEP; int base1 = 0, ups = 0, lastc = 0;
	auto to = [&](double s, int c) { while (clk < s * HZ) { feed(); if (game) base1 = t->in9801 & 4; t->in9801 = base1 | c; tick(); int q = MEM(ram)[3]; if (q != lastc) { if (dec(q) == dec(lastc) + 1) ups++; lastc = q; } } };
	for (size_t i = 0; i < L.size(); i++) { to(L[i].first, 0); int c0 = dec(MEM(ram)[3]), st = MEM(ram)[0x14], u0 = ups; to(L[i].first + L[i].second, 1); to(L[i].first + L[i].second + .3, 0); int c1 = dec(MEM(ram)[3]); fprintf(f, "%zu,%.6f,%g,%d,%d,%d,%d,1\n", i, L[i].first, L[i].second, c0, c1, ups - u0, st); }
	fclose(f); return 0;
}
// one line for every picture: hashes of all outputs at every clock, of the writes of the processor and of the memories
static int hashes(const char *out, const char *sf, long frames, int flip, int dsw) {
	std::ifstream q(sf); long fr; std::string k; std::string v; while (q >> fr >> k >> v) if (k.size() == 4 && k[0] == '9') ins.push_back({fr * CYF, (int)strtol(k.c_str(), 0, 16), (int)strtol(v.c_str(), 0, 0)});
	(void)dsw; t->osd_flip = flip; FILE *f = fopen(out, "w"); fprintf(f, "picture,outputs,writes,memories,number_of_writes\n"); u64 o = 1, w = 1; bool pw = false, pv = t->vblank; long n = 0, k2 = 0;
	while (n < frames) { feed(); tick(); o = fnv(o, u64(t->rgb) | u64(t->hblank) << 24 | u64(t->vblank) << 25 | u64(t->hsync) << 26 | u64(t->vsync) << 27 | u64(t->ce_pix) << 28);
		bool x = B(wr_level); if (x && !pw) { w = fnv(w, u64(B(a)) << 8 | B(cpu_do) | u64(cyc) << 24); k2++; } pw = x;
		if (t->vblank && !pv) { n++; fprintf(f, "%ld,%016lx,%016lx,%016lx,%ld\n", n, (long)o, (long)w, (long)mem_hash(), k2); } pv = t->vblank; }
	fclose(f); return 0;
}
// the sound with and without pauses, taken at every clock of the processor
static int soundp(const char *rom, const char *out, int n, int seed, long frames) {
	snd = true; script(seed, frames); std::vector<short> A; long c = 0; while (cyc < frames * CYF) { feed(); tick(); if (cyc != c) { c = cyc; A.push_back(t->audio); } }
	delete t; ip = 0; boot(rom); std::mt19937_64 R(seed); std::vector<long> P; for (int i = 0; i < n; i++) P.push_back((300 + R() % (frames - 330)) * CYF + R() % CYF); std::sort(P.begin(), P.end());
	FILE *f = fopen(out, "w"); fprintf(f, "pause,at_s,length_s,loudest_while_stopped,level_before,level_after,samples_since_last_pause,different\n"); c = 0; long seg = 0, bad = 0, all = 0, ab = 0; short last = 0;
	auto step = [&]() { feed(); tick(); if (cyc != c) { c = cyc; last = t->audio; seg++; all++; if (last != A[cyc - 1]) { bad++; ab++; } } };
	for (int i = 0; i <= n; i++) { long to = i < n ? P[i] : frames * CYF - 9; while (cyc < to) step(); long sg = seg, bd = bad; seg = bad = 0; if (i == n) { fprintf(f, "end,,,,,,%ld,%ld\n", sg, bd); break; }
		double len = .02 + (R() % 1000) * 6e-4; t->pause = 1; int loud = 0; long q = clk, still = 0; double at = cyc / 2.5e6; while (clk - q < len * 5e6 * DOT) { step(); if (!B(run)) { if (++still > 20) loud = std::max(loud, abs((short)t->audio)); } }
		short bf = last; t->pause = 0; long c1 = cyc; while (cyc < c1 + 3) step(); fprintf(f, "%d,%.3f,%.3f,%d,%d,%d,%ld,%ld\n", i, at, len, loud, bf, last, sg, bd); }
	fclose(f); int pk = 0; for (short x : A) pk = std::max(pk, abs(x)); printf("sound: %ld samples, %ld different, loudest %d\n", all, ab, pk); return 0;
}
static int pal(const char *out, int c, char **v) {
	script(1, 6000); FILE *f = fopen(out, "w"); fprintf(f, "picture,index,value9,rgb_on_the_board_output\n"); bool pv = t->vblank; long fr = 0; std::vector<unsigned char> img; std::string o = out;
	int k = 0; while (k < c) { feed(); tick(); if (!c_ce) continue; if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); }
		if (t->vblank && !pv) { fr++; if (fr == atol(v[k])) { for (int i = 0; i < 64; i++) fprintf(f, "%ld,%d,%03X,\n", fr, i, B(palette)[i]);
			FILE *p = fopen((o + "." + v[k] + ".ppm").c_str(), "wb"); fprintf(p, "P6 256 %zu 255\n", img.size() / 768); fwrite(img.data(), 1, img.size(), p); fclose(p);
			p = fopen((o + "." + v[k] + ".ram").c_str(), "wb"); fwrite(&MEM(bitmap)[0], 1, 0x2000, p); fwrite(&MEM(colours)[0], 1, 0x2000, p); fclose(p); k++; } img.clear(); } pv = t->vblank; }
	fclose(f); return 0;
}
int main(int c, char **v) {
	boot(v[1]); std::string m = v[2];
	if (m == "pos") { script(1, 3000); return pos(v[3], atoi(v[4])); }
	if (m == "rand") { script(1, 10000); return rnd(v[3], atoi(v[4]), atoi(v[5])); }
	if (m == "pause") return pauses(v[1], v[3], atoi(v[4]), atoi(v[5]), atoi(v[6]), atol(v[7]));
	if (m == "coin") return coin(v[3], v[4], atol(v[5]));
	if (m == "hash") return hashes(v[3], v[4], atol(v[5]), atoi(v[6]), 0);
	if (m == "sound") return soundp(v[1], v[3], atoi(v[4]), atoi(v[5]), atol(v[6]));
	if (m == "flip") { t->osd_flip = 1; return pal(v[3], c - 4, v + 4); }
	if (m == "pal") return pal(v[3], c - 4, v + 4);
	return 2;
}
