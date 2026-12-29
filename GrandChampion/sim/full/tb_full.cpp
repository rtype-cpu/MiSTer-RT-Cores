// Tests of the whole core as built (full.sv): buttons, coins, position, pause and reset go the way they go in a
// MiSTer, as commands on HPS_BUS to hps_io and from there through the core's own modules.
//
//   full speed  rom.bin seconds                    how fast this simulation is
//   full prep   rom.bin folder a|p [seconds]       states to start from: a = nobody plays, p = the game of the cab test
//   full power  rom.bin seed                       syncs from the first clock on: ROM loading, reset, position changes
//                                                  (with LOW=1 it says FAIL: the menu bit comes only after the ROMs, the lines before it are counted as wrong)
//   full sync   state seed changes                 position changes at any moment
//   full pix    state pictures [file]              what the framework samples, Flip Screen off and on
//   full coin   seed presses input state...        single presses, input 0 Coin 1 Coin B 2 Service, one per state and turn
//   full coins  seed presses state...              up to 7 presses in a row, any input, also overlapping ones
//   full start  seed presses state...              a second coin while the first one starts the game
//   full nine   state                              what happens at 9 credits
//   full pause  seed pauses state                  pauses, some during coin presses, against the same run without them
//   full long   state seconds                      one long pause
//   full reset  rom.bin seed resets state...       Reset from the menu
// A state is a file of "prep" and fits only the program that wrote it. Times: g = clocks in which the game runs.
#include "Vfull.h"
#include "Vfull___024root.h"
#include "verilated.h"
#include "verilated_save.h"
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <functional>
#include <map>
#include <random>
#include <string>
#include <vector>
typedef uint64_t u64; typedef uint32_t u32;
#define E(x) r->full__DOT__emu__DOT__##x
#define B(x) r->full__DOT__emu__DOT__board__DOT__##x
#define MEM(m) B(m##__DOT__mem)
const double HZ = 49.152e6; const u64 MS = 49152;
const bool LOW = getenv("LOW");                                         // LOW=1: with "Line Rate (added)" on 15.75 kHz, bit 11
const long W = LOW ? 390 : 384, P = LOW ? 390 * 260 : 384 * 264; const u64 FRAME = P * 8;
enum { RIGHT, LEFT, DOWN, UP, GAS, SHIFT, COIN, COINB, SERVICE, PAUSE };

struct Cmd { bool file; std::vector<uint16_t> w; };
struct Px { u32 rgb; bool hb, vb, hs, vs; bool operator==(const Px &o) const { return rgb == o.rgb && hb == o.hb && vb == o.vb && hs == o.hs && vs == o.vs; } };
struct Pod { u64 n, g, ups; u32 joy, status; int cr; };

struct Sim {
	Vfull *t; Vfull___024root *r; Pod p{};
	std::deque<Cmd> q; size_t qi = 0; int sub = 0, pace = 6; bool gap = false;
	Px pre, post; bool ce = false, run = true;                          // of the last clock: before and after its edge
	std::function<void()> each;                                         // after every clock
	Sim() { t = new Vfull; r = t->rootp; t->clk = 0; t->eval(); }
	Px px() { return {(u32)E(rgb), (bool)E(hblank), (bool)E(vblank), (bool)E(hsync), (bool)E(vsync)}; }
	int credits() { return MEM(work_ram)[0x253]; }
	int ram(int a) { return MEM(work_ram)[a & 0x3ff]; }
	void bus() {
		t->io_strobe = 0;
		if (q.empty()) return;
		if (gap) { t->io_uio = t->io_fpga = 0; if (++sub == 6) { sub = 0; gap = false; qi = 0; q.pop_front(); } return; }
		Cmd &c = q.front();
		if (sub == 0) { t->io_uio = !c.file; t->io_fpga = c.file; t->io_din = c.w[qi]; }
		if (sub == 2) t->io_strobe = 1;
		if (++sub >= (c.file ? pace : 6)) { sub = 0; if (++qi == c.w.size()) gap = true; }
	}
	void tick() {
		bus();
		t->clk = 0; t->eval();
		ce = E(ce_pix); pre = px(); run = B(run_r);
		t->clk = 1; t->eval();
		post = px(); p.n++; p.g += run;
		int c = credits(); if (c != p.cr) { if (c > p.cr) p.ups += c - p.cr; p.cr = c; }
		if (each) each();
	}
	void real(u64 n) { while (n--) tick(); }
	void flush() { while (!q.empty()) tick(); }
	void joy(u32 j) { p.joy = j; q.push_back({false, {2, (uint16_t)j, (uint16_t)(j >> 16)}}); }
	void press(int b, bool on) { joy(on ? p.joy | 1u << b : p.joy & ~(1u << b)); }
	void stat(u32 s) { if (LOW) s |= 1 << 11; p.status = s; Cmd c{false, {0x1e, (uint16_t)s, (uint16_t)(s >> 16), 0, 0, 0, 0, 0, 0}}; q.push_back(c); }
	void pos(int h, int v) { stat((p.status & ~0xff0000u) | (h & 15) << 16 | (v & 15) << 20); }
	void file(int index, const std::vector<unsigned char> &d) {
		q.push_back({true, {0x55, (uint16_t)index}}); q.push_back({true, {0x53, 1}});
		Cmd c{true, {0x54}}; for (auto b : d) c.w.push_back(b); q.push_back(c); q.push_back({true, {0x53, 0}});
	}
	void save(const std::string &f) { flush(); VerilatedSave s; s.open(f.c_str()); if (!s.isOpen()) { perror(f.c_str()); exit(2); } s.write(&p, sizeof p); s << *t; s.close(); }
	void load(const std::string &f) {
		q.clear(); qi = sub = 0; gap = false; VerilatedRestore s; s.open(f.c_str()); if (!s.isOpen()) { perror(f.c_str()); exit(2); }
		s.read(&p, sizeof p); s >> *t; s.close(); t->osd = 0; t->eval(); run = B(run_r);
	}
	void boot(const std::vector<unsigned char> &rom) { t->RESET = 1; real(100); t->RESET = 0; stat(0); file(0, rom); file(254, {0x00, 0x55, 0, 0, 0, 0, 0, 0}); flush(); }
};
std::vector<unsigned char> read(const char *n) {
	std::vector<unsigned char> d; FILE *f = fopen(n, "rb"); if (!f) { perror(n); exit(2); } int c; while ((c = fgetc(f)) != EOF) d.push_back(c); fclose(f); return d;
}
double sec(u64 n) { return n / HZ; }

// Counts the syncs of one place, one call per dot
struct Syncs {
	long d = 0, hs = 0, vs = 0, badw = 0, badv = 0, wild = 0, moved_h = 0, moved_v = 0, inpic = 0, lines = 0, badn = 0; long hr = -1, vr = -1, last_h = -1, last_v = -1; bool ph = false, pv = false, first = true;
	void dot(bool h, bool v, bool active) {
		d++; if (first) { ph = h; pv = v; first = false; }
		if (h && !ph) { hs++; lines++; if (last_h >= 0 && d - last_h != W) { moved_h++; if (labs(d - last_h - W) > 32) wild++; } last_h = hr = d; }
		if (!h && ph && hr >= 0 && d - hr != 32) badw++;
		if (v && !pv) {
			vs++; if (last_v >= 0) { if (d - last_v != P) { moved_v++; if (labs(d - last_v - P) > 15 * W + 32) wild++; }
				long want = lround((d - last_v) / double(W)); if (labs(lines - want) > 0) badn++; }
			lines = 0; last_v = vr = d;
		}
		if (!v && pv && vr >= 0 && d - vr != W * 8) badv++;
		if ((h || v) && active) inpic++;
		ph = h; pv = v;
	}
	bool ok() { return !badw && !badv && !wild && !inpic && !badn; }
	void print(const char *n) { printf("%s: %ld dots, %ld hsyncs, %ld vsyncs; hsync not 32 dots %ld, vsync not 8 lines %ld, missing or doubled %ld, wrong number of hsyncs in a picture %ld, sync inside the picture %ld; lines longer or shorter by a change %ld, pictures %ld  %s\n",
		n, d, hs, vs, badw, badv, wild, badn, inpic, moved_h, moved_v, ok() ? "ok" : "WRONG"); }
};

struct Drive { u64 at; int bit; bool on; };
std::vector<Drive> cab() {                                             // PLAN.txt, seconds from the start of the core
	std::vector<Drive> v; auto k = [&](double a, double b, int bit) { v.push_back({(u64)(a * HZ), bit, true}); v.push_back({(u64)(b * HZ), bit, false}); };
	k(8, 8.1, COIN); k(11, 11.5, COINB); k(14, 16, SERVICE); k(19, 123, GAS); k(27, 27.2, SHIFT);
	for (double s = 22; s < 88; s += 4) { k(s, s + .2, RIGHT); k(s + .4, s + .6, LEFT); }
	for (double s = 90.2; s < 118; s += 4) { k(s, s + .2, RIGHT); k(s + .4, s + .6, LEFT); }
	std::sort(v.begin(), v.end(), [](const Drive &a, const Drive &b) { return a.at < b.at; }); return v;
}
void ppm(const char *n, const std::vector<u32> &p) { FILE *f = fopen(n, "wb"); if (!f) return; fprintf(f, "P6 256 224 255\n"); for (u32 c : p) { fputc(c >> 16, f); fputc(c >> 8, f); fputc(c, f); } fclose(f); }

// Hash of what the game does, one value per picture of the game
struct Trace {
	std::vector<u64> mem, wr, pic; u64 hw = 0, hp = 0; bool vb = false;
	static void mix(u64 &h, u64 v) { h = (h ^ v) * 0x9E3779B97F4A7C15ull; h ^= h >> 29; }
	void step(Sim &s, u64 g0) {
		auto *r = s.r;
		if (!s.run) return;
		int w = B(pwr); if (w & 1) mix(hw, (s.p.g - g0) << 24 | (B(a)[0] & 0xff) << 8 | B(d)[0]); if (w & 2) mix(hw, (s.p.g - g0) << 24 | 1 << 20 | (B(a)[1] & 0xff) << 8 | B(d)[1]);
		if (B(sound__DOT__swr)) mix(hw, (s.p.g - g0) << 24 | B(sound__DOT__a) << 8 | B(sound__DOT__d));
		if (s.ce) mix(hp, (u64)s.pre.rgb << 4 | s.pre.hb << 3 | s.pre.vb << 2 | s.pre.hs << 1 | s.pre.vs);
		bool v = B(vbl_start);
		if (v && !vb) {
			u64 h = 0; auto all = [&](auto &m, int n) { for (int i = 0; i < n; i++) mix(h, m[i]); };
			all(MEM(work_ram), 1024); all(MEM(rad_ram), 1024); all(MEM(text_ram), 1024); all(MEM(obj_ram), 256); all(MEM(left_ram), 2048); all(MEM(right_ram), 2048); all(MEM(cen_ram), 2048); all(MEM(swork_ram), 1024);
			all(B(sound__DOT__ram__DOT__mem), 1024); all(B(o0), 16); all(B(o1), 16);
			mem.push_back(h); wr.push_back(hw); pic.push_back(hp); hw = hp = 0;
		}
		vb = v;
	}
};

int main(int argc, char **argv)
{
	if (argc < 3) { fprintf(stderr, "see the head of tb_full.cpp\n"); return 2; }
	setvbuf(stdout, nullptr, _IOLBF, 0);
	std::string what = argv[1]; Sim s; auto *r = s.r;
	auto num = [&](int i) { return atol(argv[i]); };
	std::vector<std::string> states; auto rest = [&](int i) { for (; i < argc; i++) states.push_back(argv[i]); };
	auto logu = [](std::mt19937 &g, double a, double b) { return a * pow(b / a, g() / 4294967296.0); };

	if (what == "speed") {
		auto t0 = std::chrono::steady_clock::now(); bool rn = false; Trace tr; s.each = [&]() { if (B(rst_n) != rn) { rn = B(rst_n); printf("%.4f s: %s\n", sec(s.p.n), rn ? "runs" : E(reset) ? "reset" : "watchdog"); } tr.step(s, 0); }; s.boot(read(argv[2])); s.real((u64)(atof(argv[3]) * HZ));
		double d = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
		printf("%.0f clocks a second, %.1f s for one second; game %s\n", s.p.n / d, d / sec(s.p.n), B(rst_n) ? "runs" : "in reset"); u64 h = 0; for (size_t i = 0; i < tr.mem.size(); i++) { Trace::mix(h, tr.mem[i]); Trace::mix(h, tr.wr[i]); Trace::mix(h, tr.pic[i]); } printf("%zu pictures, hash %016llx\n", tr.mem.size(), (unsigned long long)h); return 0;
	}
	if (what == "prep") {
		bool play = argv[4][0] == 'p'; s.boot(read(argv[2])); auto ev = cab(); size_t e = 0; u64 g0 = s.p.g; int k = 0; std::string dir = argv[3];
		std::vector<u32> pic; bool pv = false; u64 next = 0;
		for (int sc = 1; sc <= (argc > 5 ? num(5) : play ? 121 : 61); sc++) {
			while (s.p.g - g0 < (u64)sc * (u64)HZ) {
				while (play && e < ev.size() && ev[e].at <= s.p.g - g0) { s.press(ev[e].bit, ev[e].on); e++; }
				s.tick();
				if (s.ce) { if (!s.pre.hb && !s.pre.vb) pic.push_back(s.pre.rgb); if (s.pre.vb && !pv) { if (pic.size() == 57344 && s.p.n >= next) { char n[300]; snprintf(n, 300, "%s/%c%03d.ppm", dir.c_str(), argv[4][0], sc); ppm(n, pic); next = s.p.n + (u64)HZ; } pic.clear(); } pv = s.pre.vb; }
			}
			char n[300]; snprintf(n, 300, "%s/%c%03d.st", dir.c_str(), argv[4][0], sc); s.save(n); k++;
			printf("%d s: credits %d, coins counted %llu, lamp %d fog %d radar %d, game %d demo %d\n", sc, s.credits(), (unsigned long long)s.p.ups, B(o0)[0] >> 4 & 1, B(o0)[0] >> 6 & 1, B(o0)[0] >> 7, s.ram(4), s.ram(0x87));
		}
		return 0;
	}
	if (what == "power" || what == "sync") {
		bool power = what == "power"; std::mt19937 g(num(3)); Syncs core, vga; std::map<std::pair<int, int>, long> taken; int hset = 0, vset = 0; long quick = 0, in_h = 0, in_v = 0, changes = 0, both = 0, takes = 0;
		if (!power) { s.load(argv[2]); hset = B(h_set); vset = B(v_set); }
		bool rst = false; long resets = 0, first_pic = -1, blank_bad = 0; long dots = 0;
		s.each = [&]() {
			bool c = B(h_set) != hset || B(v_set) != vset; if (c) { takes++; hset = B(h_set); vset = B(v_set); }
			if (c) taken[{B(v), B(h)}]++;                                 // after the edge: the dot that follows
			if (s.ce) { dots++; core.dot(s.post.hs, s.post.vs, !s.post.hb && !s.post.vb); if (first_pic < 0 && !s.post.vb && !s.post.hb) first_pic = dots; if ((s.post.hb || s.post.vb) && s.post.rgb) blank_bad++; }
			if (s.t->CE_PIXEL) vga.dot(s.t->VGA_HS, s.t->VGA_VS, s.t->VGA_DE);
			if (E(reset) && !rst) resets++; rst = E(reset);
		};
		long want = power ? 400 : num(4); u64 end = 0;
		auto change = [&]() {
			int h = g() & 15, v = g() & 15, k = g() % 4;                       // both together twice as often
			if (k == 0) h = s.p.status >> 16 & 15; else if (k == 1) v = s.p.status >> 20 & 15; else both++;
			if (((unsigned)h) == (s.p.status >> 16 & 15) && ((unsigned)v) == (s.p.status >> 20 & 15)) return;
			if (s.post.hs) in_h++; if (s.post.vs) in_v++;
			s.pos(h, v); changes++; };
		u64 next = 0; int burst = 0;
		auto step = [&]() {
			if (s.p.n >= next && s.q.size() < 3) {
				int k = g() % 8;
				if (k == 0 && !s.post.hs) { s.tick(); return; }                 // some of them on purpose in a sync
				if (k == 1 && !s.post.vs && g() % 4000) { s.tick(); return; }
				change(); if (burst) { burst--; quick++; next = s.p.n + 100 + g() % 20000; } else { if (g() % 6 == 0) burst = 1 + g() % 5; next = s.p.n + 1000 + g() % (2 * FRAME); }
			}
			s.tick(); };
		if (power) {
			auto rom = read(argv[2]); s.pace = 60; s.t->RESET = 1; s.real(5 * MS); s.t->RESET = 0; s.real(20 * MS);
			printf("before the ROMs: "); core.print("core");
			for (int turn = 0; turn < 3; turn++) {                             // the bytes come slowly, a load lasts some pictures
				s.file(0, rom); bool c = turn > 0; u64 a = s.p.n; while (!s.q.empty()) { if (c && s.p.n % 300000 == 0) { int h = g() & 15, v = g() & 15; s.p.status = (s.p.status & ~0xff0000u) | h << 16 | v << 20; s.q.insert(s.q.begin() + (s.q.size() > 1), {false, {0x1e, (uint16_t)s.p.status, (uint16_t)(s.p.status >> 16)}}); changes++; } s.tick(); }
				printf("ROMs loaded, %.1f pictures\n", (double)(s.p.n - a) / FRAME); s.file(254, {0, 0x55}); s.flush(); s.real(30 * MS);
			}
			core.print("up to here, core"); vga.print("up to here, connector");
			while (changes < want) {
				step(); if (g() % (3 * FRAME) == 0) { s.stat(s.p.status | 1); u64 e = s.p.n + 1000 + g() % (3 * FRAME); while (s.p.n < e) step(); s.stat(s.p.status & ~1u); }
				if (g() % (9 * FRAME) == 0) { s.t->RESET = 1; s.real(1 + g() % FRAME); s.t->RESET = 0; }
			}
		} else while (changes < want) step();
		end = s.p.n + 3 * FRAME; while (s.p.n < end) s.tick();
		printf("%ld changes (%ld of both values, %ld quickly after another, %ld during hsync, %ld during vsync), %ld new values taken over, %ld resets\n", changes, both, quick, in_h, in_v, takes, resets);
		for (auto &k : taken) printf("taken over at the end of dot %d of line %d: %ld times\n", k.first.second - 1, k.first.first, k.second);
		printf("first dot of a picture after %ld dots; dots with colour in the blanking: %ld\n", first_pic, blank_bad);
		core.print("core"); vga.print("connector");
		bool ok = core.ok() && vga.ok() && taken.size() == 1 && !blank_bad; printf("%s\n", ok ? "PASS" : "FAIL"); return !ok;
	}
	if (what == "pix") {
		long total = num(3); bool all = true;
		for (int flip = 0; flip < 2; flip++) {
			s.load(argv[2]); s.each = nullptr; s.stat(flip ? 0x80 : 0); s.real(3 * FRAME); while (!(B(v) == 241 && B(h) == 300)) s.tick();
			long dots = 0, differ = 0, unstable = 0, held = 0, same_after = 0, changes_at[8] = {0}, pics = 0, vgabad = 0, goldbad = 0, sizebad = 0, shiftbad = 0, picdots = 0; int since = 0; bool lamp = false, fog = false, radar = false;
			std::vector<u32> core, vga, gold(57344); Px last = s.post, before = s.pre; int gx = 0, gl = -1; bool pv = true, pvv = true, pde = false, phb = true; long hs_core = 0, hs_vga = 0, dc = 0, dv = 0; bool phs = false, phv = false; std::vector<long> oc, ov;
			long taps = 0, tapbad = 0; Px sampled{}; bool have = false;
			FILE *df = argc > 4 ? fopen((std::string(argv[4]) + (flip ? ".1" : ".0")).c_str(), "wb") : nullptr;
			while (pics < total) {
				s.tick();
				if (df && s.ce) { u32 x = s.pre.rgb | s.pre.hb << 24 | s.pre.vb << 25 | s.pre.hs << 26 | s.pre.vs << 27; fwrite(&x, 4, 1, df); }
				lamp |= B(o0)[0] >> 4 & 1; fog |= B(o0)[0] >> 6 & 1; radar |= B(o0)[0] >> 7;
				since = s.ce ? 0 : since + 1;                                    // clocks after the edge with ce_pix
				if (!(s.pre == last)) unstable++;                                // nothing moves between two clock edges
				if (!(s.post == s.pre)) changes_at[since & 7]++;
				last = s.post;
				if (s.ce) {
					dots++; if (s.pre == s.post) same_after++; else differ++;
					if (have && !(sampled == s.pre)) held++;                        // was the same during all clocks of the dot
					have = false;
					if (B(seen)) { int l = B(line); if (l != gl) { gx = 0; gl = l; } if (l >= 16 && l < 240 && gx < 256) gold[(l - 16) * 256 + gx] = B(colour); gx++; } else gl = -1;
					if (!s.pre.hb && !s.pre.vb) core.push_back(s.pre.rgb);
					dc++; if (s.pre.hs && !phs) hs_core = dc; phs = s.pre.hs; if (!s.pre.hb && phb && !s.pre.vb) oc.push_back(dc - hs_core); phb = s.pre.hb;
				}
				if (since == 1) { sampled = s.pre; have = true; }
				if (s.t->CE_PIXEL) {
					dv++; if (s.t->VGA_HS && !phv) hs_vga = dv; phv = s.t->VGA_HS; if (s.t->VGA_DE && !pde) ov.push_back(dv - hs_vga); pde = s.t->VGA_DE;
					if (s.t->VGA_DE) vga.push_back(s.t->VGA_R << 16 | s.t->VGA_G << 8 | s.t->VGA_B);
				}
				if (B(v) == 241 && B(h) == 300 && s.ce) {
					pics++; if (core.size() != 57344 || vga.size() != 57344) sizebad++;
					else for (int i = 0; i < 57344; i++) { picdots++; if (core[i] != vga[i] && vgabad++ < 12) printf("  line %d dot %d: core %06X connector %06X\n", i / 256, i % 256, core[i], vga[i]); goldbad += core[i] != gold[flip ? 57343 - i : i]; }
					if (oc != ov) shiftbad++;
					core.clear(); vga.clear(); oc.clear(); ov.clear();
				}
			}
			if (df) fclose(df);
			bool ok = !unstable && !held && !vgabad && !goldbad && !sizebad && !shiftbad; all &= ok;
			printf("%s flip %d: %ld pictures (lamp %d fog %d radar %d), %ld dots incl. blanking\n", argv[2], flip, pics, lamp, fog, radar, dots);
			printf("  rgb, blanks, syncs just before and just after the edge with ce_pix: %ld equal, %ld differ (a new dot begins there)\n", same_after, differ);
			printf("  dots whose data moved between the clock after that edge and the next one: %ld; changes per clock after ce_pix 0..7:", held); for (long c : changes_at) printf(" %ld", c);
			printf("\n  picture dots: %ld; at the connector other than in the core: %ld; in the core other than drawn by video.sv: %ld; pictures of another size: %ld; place to hsync other: %ld  %s\n", picdots, vgabad, goldbad, sizebad, shiftbad, ok ? "ok" : "WRONG");
		}
		return !all;
	}
	const char *names[] = {"Coin", "Coin B", "Service"};
	int gapmax = 0, gapnow = 0, cnt = -1; long gaps[40] = {0};          // pictures without the interrupt that reads the coins
	auto irq = [&]() { static bool v = false; bool x = B(vbl_start) && s.run; if (x && !v) { int c = s.ram(0x95); if (c == cnt) { gapnow++; gapmax = std::max(gapmax, gapnow); } else { if (gapnow) gaps[std::min(gapnow, 39)]++; gapnow = 0; } cnt = c; } v = x; };
	auto gapsum = [&]() { printf("pictures in a row without the interrupt that reads the coins: at most %d;", gapmax); for (int i = 1; i < 40; i++) if (gaps[i]) printf(" %d: %ld times", i, gaps[i]); printf("\n"); };
	if (what == "coin") {
		std::mt19937 g(num(2)); long n = num(3), lost = 0, twice = 0, good = 0, isshort = 0; int in = num(4); rest(5); s.each = irq;
		for (long i = 0; i < n; i++) {
			std::string f = states[i % states.size()]; s.load(f); cnt = -1; gapnow = 0; s.real(g() % (u64)(HZ / 4)); u64 a = s.p.ups; int c0 = s.credits(); double d = i % 3 == 0 ? 0.02 + (g() % 100) * 1e-4 : logu(g, 0.02, 2);
			isshort += d < 0.035; s.press(COIN + in, true); s.real((u64)(d * HZ)); s.press(COIN + in, false); s.real(200 * MS); long u = s.p.ups - a;
			if (u == 0) lost++; else if (u > 1) twice++; else good++;
			if (u != 1) printf("  %s %s: %.4f s counted %ld times, credits before %d, line %d of the picture\n", f.c_str(), names[in], d, u, c0, B(v));
		}
		printf("%s: %ld presses of 0.02 to 2 s (%ld shorter than 0.035), %ld counted once, %ld lost, %ld more than once  %s\n", names[in], n, isshort, good, lost, twice, lost + twice ? "FAIL" : "PASS"); gapsum(); return lost + twice != 0;
	}
	if (what == "coins" || what == "start") {
		std::mt19937 g(num(2)); long n = num(3), done = 0, bad = 0, per[3] = {0}, over = 0; bool start = what == "start"; rest(4); s.each = irq; size_t k = 0;
		while (done < n) {
			std::string f = states[k++ % states.size()]; s.load(f); cnt = -1; gapnow = 0; u64 a = s.p.ups; long want = 0, m = start ? 1 + g() % 3 : 5 + g() % 3; std::string list; m = std::min(m, 8L - s.credits() - start);
			if (start) { s.real(g() % (u64)HZ); s.press(COIN, true); s.real(60 * MS); s.press(COIN, false); want++; per[0]++; }
			for (long i = 0; i < m; i++) {
				s.real((u64)((start ? logu(g, 0.08, 5) : logu(g, 0.08, 1.2)) * HZ)); int in = g() % 3; double d = g() % 3 ? logu(g, 0.02, start ? 0.3 : 2) : 0.02; char b[80];
				if (!start && g() % 4 == 0 && i + 1 < m) {                          // two inputs overlapping
					int j = (in + 1 + g() % 2) % 3; s.press(COIN + in, true); s.real((u64)(d * HZ * (g() % 100) / 100)); s.press(COIN + j, true); s.real((u64)(d * HZ)); s.press(COIN + in, false); s.real(g() % (100 * MS)); s.press(COIN + j, false);
					want += 2; i++; per[in]++; per[j]++; over++; snprintf(b, 80, " %s+%s %.3f", names[in], names[j], d);
				} else { s.press(COIN + in, true); s.real((u64)(d * HZ)); s.press(COIN + in, false); want++; per[in]++; snprintf(b, 80, " %s %.3f", names[in], d); }
				list += b;
			}
			s.real(700 * MS); long u = s.p.ups - a; done += want; if (u != want) { bad++; printf("  %s:%s: %ld presses, %ld counted, credits %d\n", f.c_str(), list.c_str(), want, u, s.credits()); }
		}
		printf("%s: %ld presses (Coin %ld, Coin B %ld, Service %ld; %ld pairs overlapping) in %zu runs, runs with a wrong count: %ld  %s\n", start ? "while the game starts" : "several in a row", done, per[0], per[1], per[2], over, k, bad, bad ? "FAIL" : "PASS"); gapsum(); return bad != 0;
	}
	if (what == "nine") {
		s.load(argv[2]); u64 a = s.p.ups; int n = 0; auto one = [&](int in, int ms) { s.press(COIN + in, true); s.real((u64)ms * MS); s.press(COIN + in, false); s.real(300 * MS); n++; printf("press %d %s %d ms: credits %d, counted %llu, slots %s\n", n, names[in], ms, s.credits(), (unsigned long long)(s.p.ups - a), B(o0)[9] & 2 ? "open" : "closed"); };
		while (s.credits() < 9 && n < 12) one(n % 3, 60);
		for (int in = 0; in < 3; in++) { one(in, 20); one(in, 500); }
		bool ok = s.credits() == 9; printf("%s\n", ok ? "PASS: 9 credits, nothing more is counted" : "FAIL"); return !ok;
	}
	if (what == "pause") {
		std::mt19937 g(num(2)); long n = num(3); std::string f = argv[4]; s.load(f); u64 g0 = s.p.g, a = s.p.ups; Trace t1, t2; s.p.joy &= ~0x3ffu;
		// somebody plays: gas on and off, wheel left and right, gear
		std::vector<Drive> ev; u64 x = MS; bool gas = false; for (int i = 0; i < 4000; i++) { x += 30 * MS + g() % (300 * MS); int k = g() % 5; if (k < 2) { ev.push_back({x, k ? LEFT : RIGHT, true}); x += 20 * MS + g() % (400 * MS); ev.push_back({x, k ? LEFT : RIGHT, false}); } else if (k < 4) { gas = !gas; ev.push_back({x, GAS, gas}); } else { ev.push_back({x, SHIFT, true}); x += 60 * MS; ev.push_back({x, SHIFT, false}); } }
		size_t e = 0; std::vector<std::pair<u64, u32>> log; bool dog = false; long bites = 0; u64 paused = 0;
		auto put = [&](int b, bool on) { s.press(b, on); if (b != PAUSE) log.push_back({s.p.g - g0, s.p.joy & ~(1u << PAUSE)}); };
		s.each = [&]() { t1.step(s, g0); if (!B(rst_n) && !dog) bites++; dog = !B(rst_n); paused += !s.run; };
		auto adv = [&](u64 c) { while (c--) { while (e < ev.size() && s.p.g - g0 >= ev[e].at && s.run) { put(ev[e].bit, ev[e].on); e++; } s.tick(); } };
		put(RIGHT, false); const long room = std::min(7, 8 - s.credits()); long coins = 0, kind[5] = {0}, osd = 0, inside = 0, stopped = 0, odd = 0;
		for (long i = 0; i < n; i++) {
			adv(400 * MS + g() % (900 * MS)); int c = coins < room ? g() % 6 : 0; if (c == 5) c = 2; int in = COIN + g() % 3; bool m = g() & 1; kind[c]++; osd += m;
			if (c == 1 || c == 4) { put(in, true); adv(1000 + g() % (60 * MS)); }
			auto stop = [&](bool on) { if (m) s.t->osd = on; else { put(PAUSE, true); } };
			stop(true); u64 lim = s.p.n + 3 * FRAME; u64 up = 0; while (s.run && s.p.n < lim) adv(1); if (!s.run) stopped++; u64 n0 = s.p.n;
			auto w = [&]() { u64 k = (u64)(logu(g, 0.005, 0.5) * HZ); adv(k); };
			w(); if (!m) put(PAUSE, false);
			if (c == 1) { put(in, false); w(); } if (c == 2) { put(in, true); adv(20 * MS + g() % (300 * MS)); put(in, false); w(); inside++; } if (c == 3) { put(in, true); w(); }
			adv(5000); stop(false); lim = s.p.n + 3 * FRAME; while (!s.run && s.p.n < lim) adv(1); if (!s.run) odd++; if ((s.p.n - n0) % FRAME > 1 && (s.p.n - n0) % FRAME < FRAME - 1) odd++;
			if (c == 3 || c == 4) { adv(1000 + g() % (100 * MS)); put(in, false); }
			if (!m) { adv(30 * MS); put(PAUSE, false); } coins += c != 0;
		}
		adv(700 * MS); u64 G = s.p.g - g0; long got = s.p.ups - a; int c1 = s.credits(); size_t used = e;
		// the same without pauses; what happened during a pause happens at its moment, one after the other
		s.load(f); s.p.joy &= ~0x3ffu; a = s.p.ups; s.each = [&]() { t2.step(s, g0); }; size_t k = 0; u64 free = 0;
		while (s.p.g - g0 < G) { if (k < log.size() && s.p.g - g0 >= log[k].first && s.p.n >= free) { s.joy(log[k].second); free = k + 1 < log.size() && log[k + 1].first == log[k].first ? s.p.n + 2000 : 0; k++; } s.tick(); }
		long got2 = s.p.ups - a; size_t N = std::min(t1.mem.size(), t2.mem.size()), em = 0, ew = 0, ep = 0, fst = N; for (size_t i = 0; i < N; i++) { bool a1 = t1.mem[i] == t2.mem[i], b1 = t1.wr[i] == t2.wr[i], c2 = t1.pic[i] == t2.pic[i]; em += a1; ew += b1; ep += c2; if (!(a1 && b1 && c2) && fst == N) fst = i; }
		bool same = t1.mem.size() == t2.mem.size() && em == N && ew == N && ep == N; bool ok = same && got == coins && !bites && !odd && stopped == n;
		printf("%s seed %ld: %ld pauses (%ld by the menu), %ld took effect, %ld not whole pictures long, %.1f s in all; coins: begun before %ld, wholly inside %ld, begun inside %ld, across %ld, none %ld\n", f.c_str(), num(2), n, osd, stopped, odd, sec(paused), kind[1], kind[2], kind[3], kind[4], kind[0]);
		printf("  %ld coins pressed, %ld counted, without pauses %ld; watchdog %ld; %zu inputs of driving\n", coins, got, got2, bites, used);
		printf("  pictures of the game: %zu and %zu; memory equal %zu, writes %zu, dots %zu; first different %zu  %s\n", t1.mem.size(), t2.mem.size(), em, ew, ep, fst, ok ? "PASS" : "FAIL"); return !ok;
	}
	if (what == "long") {
		s.load(argv[2]); u64 g0 = s.p.g, a = s.p.ups; Trace t1, t2; long bites = 0, ints = 0; bool dog = false; u64 paused = 0; Syncs sy;
		s.each = [&]() { t1.step(s, g0); if (!B(rst_n) && !dog) bites++; dog = !B(rst_n); paused += !s.run; if (s.ce) sy.dot(s.post.hs, s.post.vs, !s.post.hb && !s.post.vb); };
		s.real(200 * MS); s.press(PAUSE, true); s.real(100 * MS); s.press(PAUSE, false); s.real((u64)(num(3) / 2.0 * HZ)); s.press(COINB, true); s.real(100 * MS); s.press(COINB, false); s.real((u64)(num(3) / 2.0 * HZ)); u64 at = s.p.g - g0; u64 in = s.p.ups - a; s.press(PAUSE, true); s.real(100 * MS); s.press(PAUSE, false); s.real(1000 * MS); u64 G = s.p.g - g0; long got = s.p.ups - a;
		s.load(argv[2]); s.each = [&]() { t2.step(s, g0); }; bool c = false; while (s.p.g - g0 < G) { if (!c && s.p.g - g0 >= at) { c = true; s.press(COINB, true); s.press(COINB, false); } s.tick(); }
		size_t N = std::min(t1.mem.size(), t2.mem.size()), eq = 0; for (size_t i = 0; i < N; i++) eq += t1.mem[i] == t2.mem[i] && t1.wr[i] == t2.wr[i] && t1.pic[i] == t2.pic[i];
		bool ok = !bites && got == 1 && in == 0 && eq == N && t1.mem.size() == t2.mem.size() && sy.ok();
		printf("pause of %.2f s: watchdog %ld, a coin in its middle counted %ld times, all of it afterwards; %zu of %zu pictures of the game equal to the run without a pause\n", sec(paused), bites, got, eq, N); sy.print("syncs"); (void)ints;
		printf("%s\n", ok ? "PASS" : "FAIL"); return !ok;
	}
	if (what == "reset") {
		std::mt19937 g(num(3)); long n = num(4), good = 0; rest(5); auto rom = read(argv[2]); u64 text = 0;
		auto wait = [&](int pics) { bool v = false; long bites = 0, miss = 0; int c = -1; bool d = B(rst_n); for (int i = 0; i < pics;) { s.tick(); bool x = B(vbl_start); if (x && !v) { i++; if (i > 60) { miss += s.ram(0x95) == c; } c = s.ram(0x95); } v = x; if (d && !B(rst_n)) bites++; d = B(rst_n); } return bites * 1000 + miss; };
		auto screen = [&]() { u64 h = 0; for (int i = 0; i < 1024; i++) Trace::mix(h, MEM(text_ram)[i]); return h; };
		s.boot(rom); while (!B(rst_n)) s.tick(); long w0 = wait(150); text = screen(); printf("after power-on: watchdog and missing interrupts in 2.5 s: %ld\n", w0);
		for (long i = 0; i < n; i++) {
			std::string f = states[g() % states.size()]; s.load(f); s.p.joy = 0; s.real(g() % (u64)(HZ / 2)); int how = i % 4; const char *hw[] = {"from the menu", "from the menu, coin held", "while paused by the button", "menu without pause"};
			if (how == 1) s.press(COIN, true); if (how == 2) { s.press(PAUSE, true); s.real(60 * MS); s.press(PAUSE, false); } if (how == 3) s.stat(s.p.status | 1 << 13);
			if (how != 2) s.t->osd = 1; s.real(g() % (100 * MS)); int l = B(v), d = B(h); u64 len = (u64)(logu(g, 0.0001, 0.3) * HZ); s.stat(s.p.status | 1); s.real(len); s.stat(s.p.status & ~1u); s.flush(); s.real(g() % (20 * MS)); s.t->osd = 0; if (how == 1) s.press(COIN, false);
			while (!B(rst_n)) s.tick(); long w = wait(150); bool same = screen() == text; int c0 = s.credits(); u64 a = s.p.ups; s.press(COIN, true); s.real(30 * MS); s.press(COIN, false); s.real(500 * MS); long u = s.p.ups - a; bool started = false; for (int k = 0; k < 300 && !started; k++) { s.real(FRAME); started = (s.ram(4) & 1) && !s.ram(0x87) && s.credits() == 0; }
			long w2 = wait(60); bool ok = w / 1000 == 0 && w2 / 1000 == 0 && c0 == 0 && u == 1 && started; good += ok;
			printf("%ld %s, %s, line %d dot %d, %.4f s long: watchdog %ld, pictures without interrupt %ld, text %s, credits %d, coin counted %ld, game %s  %s\n", i + 1, f.c_str(), hw[how], l, d, sec(len), w / 1000 + w2 / 1000, w % 1000, same ? "as after power-on" : "OTHER than after power-on", c0, u, started ? "started" : "NOT started", ok ? "ok" : "WRONG");
		}
		printf("%ld resets, %ld times the game started properly  %s\n", n, good, good == n ? "PASS" : "FAIL"); return good != n;
	}
	fprintf(stderr, "unknown: %s\n", what.c_str()); return 2;
}
