// Runs the board and writes pictures, sound (s16le, 48 kHz), memories and register
// writes in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw in sys tx0 ty0 tx1 ty1 (as the program reads them), joy joy1 ana ana1 spin spin1 mouse opt usejoy
//   (MiSTer controls), hadj vadj pause reset, script=<file>
//   mame=1: layer order and access times as in MAME.  odd=1: other half of the flashing sprites
//   load=1: the ROMs go through the loader of the core and not straight into the memory
//   save=n state=file: also saves everything at frame n.  from=n state=file: goes on from there
//   inj=1 m=<mame prefix> first=n: only the picture. The processors stand still, every frame the memories and
//   registers of MAME are put in, so the pictures must be the same dot for dot from any frame on.
//   step=k takes only every k-th picture (odd, so that flashing sprites keep their order).
//   inj=2 m=<mame prefix>: the 68000 waits in a loop, the sound part gets MAME's commands at MAME's times
//   chan=1: also saves the three sound chips on their own (.s3)
//   early=n: the 68000 starts n clocks before the blanking.  iearly=n: its interrupt comes n clocks before the blanking
//   stall=p: with p of 100 the SDRAM is busy with something else in a slot, at random (seed=n)
//   lock=1 m=<mame prefix>: MAME's interrupt moments. Before each picture the start of the interrupt is tried at several
//   clocks near the blanking, and the one is taken that puts the first write of the interrupt program at MAME's clock
//   rreset=n: n resets of 1 to 40 clocks at random moments, on average half a picture apart
//   stop=1 m=<mame prefix>: ends at the first register write of the 68000 that is not MAME's
//   vdelay=n vstart=n: the program sees the blanking bit end and start so many clocks later
//   vwin=n (with stop=1): n clocks around both edges of the blanking bit the program reads what MAME's read there (it writes it back)
//   wfrom=n wto=n: also saves every write of the 68000 to the memories in these pictures (.wr), and all the tries of lock
//   rpos=n: n random changes of the H and V position at random moments, a third of them during the vertical sync
//   script "coin n": coin 1 of the first pad is pressed for n clocks, from a random moment of that picture on
//   hps=1 with load=1: the pauses between the bytes are as long as the MiSTer makes them, at random
//   chip=n: seed of the memory chip's random words.  spoil=0|1|2 spoilpc=n: what a row that was opened too early does (see sdram_strict.sv)
//   junk=n: all memories start with random contents (n is the seed)
//   ephase=n: moves the slow clock of the 68000 on by n of its clocks
//   rpause=1: random pauses. The times and frame numbers saved leave the pauses out, so the files must be the same as without
//   pix=0, ram=0 or snd=0: do not save them.  every=n: memories only every n frames
// script lines: "frame name value"
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include "verilated_save.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define T(x) r->top__DOT__##x
#define B(x) r->top__DOT__board__DOT__##x
static const long HT = 384, VT = 272, PD = 8, W = 256, H = 240, SIZE = 0x1A0000;
struct Range { long lo = 1 << 30, hi = 0; void add(long v) { if (v < lo) lo = v; if (v > hi) hi = v; } };
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw",0xFF77},{"in",0xFFFF},{"sys",0x7F},{"pix",1},{"ram",1},{"snd",1},{"every",1},{"lead",0},{"step",1}};
	std::multimap<long, std::pair<std::string,long>> script; std::string state, mp;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else if (k == "state") state = v; else if (k == "m") mp = v;
		else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(SIZE, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	Verilated::randSeed(o["chip"] + 1);
	auto *t = new Vtop; auto *r = t->rootp; t->eval();
	if (o.count("spoil")) T(chip__DOT__spoil) = o["spoil"];
	if (o.count("spoilpc")) T(chip__DOT__spoil_pc) = o["spoilpc"];
	auto apply = [&]() { t->dsw = o["dsw"]; t->in_p = o["in"]; t->sys = o["sys"] & 127; t->tx0 = o["tx0"] & 4095; t->ty0 = o["ty0"] & 4095; t->tx1 = o["tx1"] & 4095; t->ty1 = o["ty1"] & 4095;
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->ana_0 = o["ana"]; t->ana_1 = o["ana1"]; t->spin_0 = o["spin"]; t->spin_1 = o["spin1"]; t->mouse = o["mouse"]; t->opt = o["opt"]; t->use_joy = o["usejoy"];
		if (!o["rpos"]) { t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; } if (!o["rpause"]) t->pause = o["pause"]; if (!o["rreset"]) t->reset = o["reset"]; t->mame = o["mame"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	long wrong = 0, refs0 = 0, fr = 0, clk = 0;
	if (!o["from"]) {
	apply(); t->reset = 1; t->loading = 1; t->pause = 0;
	do tick(); while (t->rom_wait);
	std::mt19937 rl(o["seed"] + 77), rj(o["junk"]);
	if (o["junk"]) {
		for (long i = 0; i < 0x200000; i++) T(chip__DOT__mem)[i] = rj();
		#define J(m, n) for (int i = 0; i < n; i++) { B(m##__DOT__hi__DOT__mem)[i] = rj(); B(m##__DOT__lo__DOT__mem)[i] = rj(); }
		J(video__DOT__layer__BRA__0__KET____DOT__chip__DOT__ram_map, 4096) J(video__DOT__layer__BRA__1__KET____DOT__chip__DOT__ram_map, 1024) J(video__DOT__layer__BRA__2__KET____DOT__chip__DOT__ram_map, 1024)
		J(video__DOT__pal, 1024) J(video__DOT__pal2, 1024) J(video__DOT__sprites__DOT__ram, 1024) J(ram, 8192) }
	for (long i = o["load"] ? 0 : 0x70000; i < (o["load"] ? SIZE : 0x80000); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; if (o["hps"]) for (int n = 5 + rl() % 12; n; n--) tick(); while (t->rom_wait) tick(); }
	t->rom_wr = 0;
	for (long i = 0; i < 100; i++) tick();
	auto put = [&](long d, unsigned char b) { auto &w = T(chip__DOT__mem)[d >> 1]; int s = (d & 1) * 8;
		if (o["load"]) wrong += ((w >> s) & 255) != b; else w = (w & ~(255 << s)) | b << s; };
	static const int pt[4] = {3, 1, 2, 0}, pl[4] = {1, 3, 0, 2};
	for (long i = 0; i < 0x70000; i++) put(i, rom[i]);
	for (long i = 0; i < 0x20000; i++) put(0x200000 + (i & 0x7FFF) * 4 + pt[i >> 15], rom[0x80000 + i]);
	auto tiles = [&](long from, long n, long to) { for (long i = 0; i < n; i++) { long q = n / 4, e = i % q; put(to + (e >> 5) * 128 + (e & 15) * 8 + pl[i / q] * 2 + (~e >> 4 & 1), rom[from + i]); } };
	tiles(0xA0000, 0x40000, 0x300000); tiles(0xE0000, 0x40000, 0x280000); tiles(0x120000, 0x80000, 0x380000);
	// MAME starts at the vertical blanking
	for (long i = 0; i < 2 * HT * VT * PD; i++) { tick(); if (t->vbl_tick) break; }
	for (long i = 0; i < o["lead"]; i++) tick();
	if (o["early"]) {      // the 68000 starts so many clocks before the blanking, to be in step with MAME's
		for (long i = 0; i < HT * VT * PD - o["early"]; i++) tick();
		t->loading = 0; t->reset = 0; for (long i = 0; i < o["early"]; i++) tick(); B(irq) = 0; auto &e = B(cpu__DOT__u__DOT__eCntr); e = (e + o["ephase"]) % 10; }
	B(video__DOT__odd) = o["odd"] & 1;
	t->loading = 0; t->reset = 0;
	refs0 = T(chip__DOT__refs);
	}
	else {
		VerilatedRestore z; z.open(state.c_str()); if (!z.isOpen()) { fprintf(stderr, "state\n"); return 2; } uint64_t u[2]; z >> *t >> u[0] >> u[1]; clk = u[0]; refs0 = u[1]; z.close(); fr = o["from"];
		// what the script has set before
		for (auto &e : script) if (e.first <= fr) o[e.second.first] = e.second.second;
	}
	apply();
	// what MAME had: register writes before each frame, sound commands, memories
	struct Ev { long t; unsigned a, d; }; std::vector<Ev> evs; std::vector<size_t> fend; FILE *mr = 0; size_t ei = 0, ci = 0; std::vector<unsigned char> m0(0x8800), m1(0x8800), m2(0x8800);
	#define L_(n, x) B(video__DOT__layer__BRA__##n##__KET____DOT__chip__DOT__##x)
	#define REG(n) case n: switch (k) { case 0: L_(n, ctrl0) = e.d; break; case 3: L_(n, shape) = e.d & 3; break; case 8: L_(n, sx) = e.d; break; case 9: L_(n, sy) = e.d; break; case 10: L_(n, csh) = e.d & 15; break; case 11: L_(n, rsh) = e.d & 15; } break;
	auto reg = [&](const Ev &e) { unsigned h = e.a >> 16, k = (e.a & 31) >> 1; if (h == 0x30) { if (e.a == 0x30C010) B(pri) = e.d & 7; } else if (h == 0x24) switch ((e.a & 0xFFFF) / 0x6000) { REG(0) REG(1) REG(2) } };
	auto fill = [&](long f) {   // picture f: registers and layers as at the end, sprites one frame older.
		// The script gets each picture one frame late and MAME puts the colours in only then.
		f = o["first"] + (f - o["first"]) * o["step"];
		for (int i = 0; i < (f == o["first"] ? 1 : o["step"]); i++) { m0.swap(m1); m1.swap(m2); if (fread(m2.data(), 1, 0x8800, mr) != 0x8800) return; }
		for (; ei < evs.size() && f < (long)fend.size() && ei < fend[f]; ei++) reg(evs[ei]);
		#define G(m, n, at, from) for (int i = 0; i < n; i++) { B(video__DOT__##m##__DOT__hi__DOT__mem)[i] = from[at + 2 * i]; B(video__DOT__##m##__DOT__lo__DOT__mem)[i] = from[at + 2 * i + 1]; }
		G(layer__BRA__0__KET____DOT__chip__DOT__ram_map, 4096, 0, m1) G(layer__BRA__1__KET____DOT__chip__DOT__ram_map, 1024, 0x2000, m1) G(layer__BRA__2__KET____DOT__chip__DOT__ram_map, 1024, 0x2800, m1)
		G(pal, 1024, 0x3000, m2) G(pal2, 1024, 0x3800, m2) G(sprites__DOT__ram, 1024, 0x4000, m0) B(video__DOT__sprites__DOT__cnt) = 0; };
	std::vector<Ev> cmds;
	if (o["inj"]) {
		std::ifstream g(mp + ".log"); if (!g) { fprintf(stderr, "m\n"); return 2; } std::string line; long tm; char kind[16]; unsigned x, y;
		while (std::getline(g, line)) { if (sscanf(line.c_str(), "%ld %15s %x %x", &tm, kind, &x, &y) != 4) continue;
			if (kind[0] == 'f') fend.push_back(evs.size());
			else if (kind[0] == 'm') { if (x == 0x30C014) cmds.push_back({tm, x, y & 255}); else if (x != 0x30C002) evs.push_back({tm, x, y}); } }
		mr = popen(("zcat " + mp + ".ram.gz").c_str(), "r"); fr = o["first"];
		for (long i = 0; i <= fr; i++) { m1.swap(m2); if (fread(m2.data(), 1, 0x8800, mr) != 0x8800) return 2; }
		if (o["inj"] == 1) { o["pause"] = 1; B(hold) = 1; }
		else { auto &w = T(chip__DOT__mem); auto put16 = [&](int at, int v) { w[at >> 1] = (v >> 8 & 255) | (v & 255) << 8; };
			put16(0, 0x31); put16(2, 0xBF00); put16(4, 0); put16(6, 0x400); put16(0x400, 0x60FE); }
		apply(); fill(fr);
	}
	auto gz = [&](const char *e) { return popen(("gzip -1 > " + p + e).c_str(), "w"); };
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = gz(".raw.gz"), *rm = gz(".ram.gz");
	long lastv = clk, words = 0, badw = 0, stalls = 0, sl = 0; int got = 0, gota = 0; bool seen = 0; std::mt19937 rnd(o["seed"] + 1);
	FILE *ch = o["chan"] ? fopen((p + ".s3").c_str(), "wb") : 0;
	std::vector<unsigned> img, last; long pics = 0, lhs = 0, lvs = 0, late = 0, lframes = 0, cyc[2] = {0, 0}, slow[2] = {0, 0}, worst[2] = {0, 0}, asn = 0; bool phs = 0, pvs = 0, lf = 0, pas = 0; int kind = -1;
	Range hp, vp, hs, vs; std::map<int, long> when[4]; long au_n = clk / 1000, wait = 0;
	std::vector<long> lirq; size_t li = 0; int ioff = 14, lastoff = 14; long lend = 0; std::map<long,long> locks, offs;
	if (o["lock"]) { std::ifstream g(mp + ".log"); if (!g) return 2; std::string line; long tm; unsigned x; while (std::getline(g, line)) if (sscanf(line.c_str(), "%ld main %x", &tm, &x) == 2 && x == 0x30C012) lirq.push_back(tm); }
	auto drive = [&](long c, long end, int off) { if (off > 0 ? c + off + 1 == end : false) B(irq) = 1; if (off < 0 && c > end) { if (c <= end - off) B(irq) = 0; else if (c == end - off + 1) B(irq) = 1; } };
	size_t lastmi = ~0ul; long edges = 0, edgemax = 0;
	long rwait = 400000, nres = 0, midr = 0, midh = 0; std::vector<std::pair<unsigned,int>> mw; size_t mi = 0;
	if (o["stop"]) { std::ifstream g(mp + ".log"); if (!g) return 2; std::string line; long tm; unsigned x, y; while (std::getline(g, line)) if (sscanf(line.c_str(), "%ld main %x %x", &tm, &x, &y) == 3) mw.push_back({x, (int)y}); }
	auto same = [&](unsigned a, int d) { if (!o["stop"] || mi >= mw.size()) return; if (mw[mi].first != a || mw[mi].second != d) { fprintf(stderr, "write %zu in picture %.3f: %06x %04x, MAME %06x %04x\n", mi, clk / 835584.0, a, d, mw[mi].first, mw[mi].second); frames = fr; o["stop"] = 0; return; } mi++; };
	FILE *wlf = o["wto"] ? fopen((p + ".wr").c_str(), "w") : 0, *wl = 0;
	long npos = 0, npv = 0, poswait = 1000, invw = 100, coinlen = 0, coindel = 0, vpul = 0; bool inv = 0;
	int eback = 0; long eshifts = 0, mi_e = 0; (void)mi_e; auto esh = [&](int e) { auto &x = B(cpu__DOT__u__DOT__eCntr); x = (x + e + 10) % 10; };
	long pwait = 1000000, npause = 0, heldc = 0;
	while (fr < frames) {
		if (wlf) wl = fr >= o["wfrom"] && fr < o["wto"] ? wlf : 0;
		if (o["stall"] && !B(m_wr) && ++sl >= 7) { sl = 0; if ((long)(rnd() % 100) < o["stall"]) { B(m_addr) = 0x1F0000; B(m_wr) = 1; stalls++; } }
		bool lat = B(phi2) && B(as) && B(cs_rom) && B(rwn); if (lat) { got = B(din); gota = B(a) << 1; }
		if (o["vdelay"] && lastv) { long q = clk - lastv; if (q >= 272 * HT * PD + o["vstart"]) q = o["vstart"]; bool bit = q >= o["vstart"] && q < 32 * HT * PD + o["vdelay"]; long e0 = labs((long)(clk - lastv)), e2 = labs((long)(clk - lastv) - 272 * HT * PD), e1 = labs((long)(clk - lastv) - 32 * HT * PD);
			if (o["stop"] && std::min(e0, std::min(e1, e2)) < o["vwin"] && mi < mw.size() && mw[mi].first == 0x30C002) { bool m = mw[mi].second >> 7 & 1; if (m != bit && B(phi2) && B(as) && B(rwn) && (B(a) << 1) == 0x30C002 && lastmi != mi) { lastmi = mi; edges++; edgemax = std::max(edgemax, std::min(e0, std::min(e1, e2))); } bit = m; }
			B(vbl_test) = 2 | bit; }
		if (o["lock"] && lastv && clk + 420 == lastv + HT * VT * PD) {
			while (li < lirq.size() && lirq[li] < clk) li++;
			ioff = lastoff;
			if (li < lirq.size() && lirq[li] < clk + 3320) {
				std::string sf = "/dev/shm/lock"; { VerilatedSave z; z.open(sf.c_str()); z << *t; z.close(); }
				static const int cand[] = {14, 0, 5, 10, 18, 22, 28, 34, 40, 46, 52, 58, 70, 82, 100, 120, 140, 160, 200, 240, 280, 340, 400, -6, -12, -18, -24, -30, -36, -42, -48, -60}; long best = 1 << 30; int bo = 0, be = 0;
				auto go = [&](int off, int e) { esh(e); long c = clk, end = lastv + HT * VT * PD, dt = 1 << 20; while (c < end + 3000) { drive(c, end, off); tick(); c++; if (B(wr) && (B(a) << 1) == 0x30C012) { dt = c - lirq[li]; break; } }
					VerilatedRestore z; z.open(sf.c_str()); z >> *t; z.close(); return dt; };
				int ib = B(irq); std::vector<int> cs = {lastoff}; for (int q : cand) if (q != lastoff) cs.push_back(q);
				for (int q : cs) { long dt = go(q, 0); if (wl) fprintf(wl, "# try %d %ld\n", q, dt); if (labs(dt) < labs(best)) { best = dt; bo = q; } if (labs(dt) < 5) break; }
				// right beside a step of the slow clock MAME and this 68000 round to different steps: move it by a cycle for this one interrupt
				if (labs(best) >= 5) for (int e : {-1, 1, -2, 2, -3, 3}) { for (int q : cs) { long dt = go(q, e); if (wl) fprintf(wl, "# try %d slow clock %d %ld\n", q, e, dt); if (labs(dt) < labs(best)) { best = dt; bo = q; be = e; } if (labs(dt) < 16) break; } if (labs(best) < 16) break; }
				if (be) { esh(be); eback = -be; eshifts++; }
				(void)ib; ioff = bo; locks[labs(best) < 5 ? 0 : best]++; if (be && labs(best) < 16) mi_e++; offs[bo]++; if (labs(best) >= 16) fprintf(stderr, "frame %ld: nearest %ld\n", fr, best);
			}
			lend = lastv + HT * VT * PD; }
		if (o["lock"] && lend) drive(clk, lend, ioff);
		if (o["iearly"] && lastv && clk + o["iearly"] + 1 == lastv + HT * VT * PD) B(irq) = 1;
		if (o["rreset"] && --rwait <= 0 && (t->reset || nres < o["rreset"])) { t->reset = !t->reset; if (t->reset) { nres++; midr += B(c_run); midh += B(c_req); } rwait = 1 + rnd() % (t->reset ? 40 : 800000); }
		if (npos < o["rpos"] && lhs && --poswait <= 0) { poswait = 1 + rnd() % 900000; if (rnd() % 3 == 0 && !t->vsync) inv = 1; else { t->h_adj = rnd() & 15; t->v_adj = rnd() & 15; npos++; } }
		if (inv && t->vsync && --invw <= 0) { inv = 0; invw = rnd() % 12000; t->h_adj = rnd() & 15; t->v_adj = rnd() & 15; npos++; npv++; }
		if (coinlen) { if (coindel) coindel--; else coinlen--; t->joy_0 = o["joy"] | (coinlen && !coindel ? 0x100 : 0); }
		bool held = o["rpause"] && B(hold); if (o["rpause"] && --pwait <= 0) { t->pause = !t->pause; pwait = 1 + rnd() % (t->pause ? 2500000 : 9000000); npause += t->pause; }
		tick(); if (held) heldc++; else clk++; bool vt = t->vbl_tick && !(o["rpause"] && B(hold)); if (vt) lastv = clk;
		if (t->reset) seen = 0; else if (B(as)) seen |= lat; else { if (seen) { words++; if (got != (rom[gota] << 8 | rom[gota + 1])) { if (!badw++) fprintf(stderr, "wrong word at %ld: %06x %04x\n", clk, gota, got); } } seen = 0; }
		if (o["inj"] == 2) while (ci < cmds.size() && clk >= cmds[ci].t) { B(sound__DOT__latch) = cmds[ci++].d; B(sound__DOT__pending) = 1; }
		if (B(wr)) { unsigned a = B(a) << 1, h = a >> 16, l = a & 0xFFFF; int d = B(dout), v = B(video__DOT__v);
			if (wl) fprintf(wl, "%ld %06x %04x\n", clk, a, d);
			if (a == 0x30C012 && eback) { esh(eback); eback = 0; }
			if (h == 0x30) { fprintf(lg, "%ld main %06x %04x\n", clk, a, d); same(a, d); }
			else if (h == 0x24) { if (l < 0x18 || (l >= 0x6000 && l < 0x6018) || (l >= 0xC000 && l < 0xC018)) { fprintf(lg, "%ld main %06x %04x\n", clk, a, d); same(a, d); } else when[0][v]++; }
			else if (h == 0x31) when[(l & 0xC000) == 0 ? 1 : (l & 0xF800) == 0xC000 ? 2 : 3][v]++; }
		if (B(sound__DOT__we) && B(sound__DOT__ce_cpu)) { int a = B(sound__DOT__a); if (a >= 0x800 && a < 0x4000) fprintf(lg, "%ld snd %04x %02x\n", clk, a, B(sound__DOT__dout)); }
		if (B(phi1)) { bool as = B(as);
			if (as) { if (!pas) { asn = 0; kind = B(cs_rom) ? 0 : B(cs_24) ? 1 : -1; } asn++; }
			else if (pas && kind >= 0) { cyc[kind]++; if (asn > 3) slow[kind]++; if (asn - 3 > worst[kind]) worst[kind] = asn - 3; }
			pas = as; }
		if (B(late)) { late++; lf = 1; }
		if (o["snd"] && clk / 1000 > au_n) { au_n++; short x = (short)t->audio; fwrite(&x, 2, 1, au);
			if (ch) { short q[3] = {(short)B(sound__DOT__fm), (short)B(sound__DOT__opl), (short)B(sound__DOT__voice)}; fwrite(q, 2, 3, ch); } }
		if (t->ce_pix) {
			if (t->hsync && !phs) { if (lhs) hp.add(clk - lhs); lhs = clk; }
			if (!t->hsync && phs && lhs) hs.add(clk - lhs);
			if (t->vsync && !pvs) { if (lvs) vp.add(clk - lvs); lvs = clk; }
			if (!t->vsync && pvs && lvs) { vs.add(clk - lvs); vpul++; }
			phs = t->hsync; pvs = t->vsync;
			if (!held && !t->hblank && !t->vblank) img.push_back(t->rgb);
		}
		// the last dots leave the mixer some clocks after the blanking starts
		if (vt) { wait = 40;
			lframes += lf; lf = 0;
			fprintf(lg, "%ld frame %04lx 0\n", clk, fr);
			auto pair = [&](auto &hi, auto &lo, int n) { std::vector<unsigned char> q(n * 2); for (int i = 0; i < n; i++) { q[2 * i] = hi[i]; q[2 * i + 1] = lo[i]; } fwrite(q.data(), 1, q.size(), rm); };
			if (o["ram"] && fr % o["every"] == 0) {
				#define P(m, n) pair(B(video__DOT__##m##__DOT__hi__DOT__mem), B(video__DOT__##m##__DOT__lo__DOT__mem), n)
				P(layer__BRA__0__KET____DOT__chip__DOT__ram_map, 4096); P(layer__BRA__1__KET____DOT__chip__DOT__ram_map, 1024); P(layer__BRA__2__KET____DOT__chip__DOT__ram_map, 1024);
				P(pal, 1024); P(pal2, 1024); P(sprites__DOT__ram, 1024); pair(B(ram__DOT__hi__DOT__mem), B(ram__DOT__lo__DOT__mem), 8192);
			}
		}
		if (wait && !--wait) {
			if (fr != o["from"] && fr != o["first"] && img.size() != W * H) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size());
			img.resize(W * H);
			if (o["pix"] && img != last) { fwrite(img.data(), 4, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1);
			fr++; if (fr % 20 == 0) { fflush(ix); fflush(rw); fflush(rm); fflush(lg); fflush(au); }
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			apply(); if (o["coin"]) { coinlen = o["coin"]; coindel = 1 + rnd() % 800000; o["coin"] = 0; } if (mr) fill(fr);
			if (fr == o["save"]) { VerilatedSave z; z.open(state.c_str()); uint64_t u[2] = {(uint64_t)clk, (uint64_t)refs0}; z << *t << u[0] << u[1]; z.close(); }
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %.2f lines; clocks per line %ld-%ld, per picture %ld-%ld, sync pulses %ld-%ld and %ld-%ld\n", 48000.0 / hp.hi, 48e6 / vp.hi, double(vp.hi) / hp.hi, hp.lo, hp.hi, vp.lo, vp.hi, hs.lo, hs.hi, vs.lo, vs.hi);
	printf("lines not finished in time %ld in %ld frames; SDRAM: %ld rules broken, %.1f refreshes per 64 ms; program reads with waits %ld of %ld, at most %ld clocks; picture chips %ld of %ld, at most %ld", late, lframes, (long)T(chip__DOT__bad), (T(chip__DOT__refs) - refs0) * 3072000.0 / clk, slow[0], cyc[0], worst[0], slow[1], cyc[1], worst[1]);
	printf("; rows opened too early %ld", (long)T(chip__DOT__early));
	printf("; %ld words taken from the program ROM, %ld wrong, %ld slots taken away", words, badw, stalls);
	if (o["lock"]) { printf("; interrupts at MAME's clock %ld", locks[0]); for (auto &e : locks) if (e.first) printf(", %ld clocks away %ld", e.first, e.second); printf(" (slow clock moved a cycle %ld times; start", eshifts); for (auto &e : offs) printf(" %ld:%ld", e.first, e.second); printf(")"); }
	if (mi) printf("; %zu register writes as in MAME, %s", mi, o["stop"] ? "all" : "then another one");
	if (o["vwin"]) printf("; %ld reads of the blanking bit beside its edge taken from MAME, at most %ld clocks from it", edges, edgemax);
	if (o["rpos"]) printf("; %ld position changes, %ld during the vertical sync, %ld vertical pulses in %ld pictures", npos, npv, vpul, fr);
	if (o["rreset"]) printf("; %ld resets, %ld in the middle of a program read, %ld just before one", nres, midr, midh);
	if (o["rpause"]) printf("; %ld pauses, %.3f pictures left out", npause, heldc / 835584.0);
	if (o["load"]) printf("; %ld bytes loaded wrong", wrong);
	printf("\n");
	const char *nm[] = {"layers", "colours", "sprites"};
	for (int i = 0; i < 3; i++) { long vis = 0, all = 0; for (auto &q : when[i]) { all += q.second; if (q.first >= 8 && q.first < 248) vis += q.second; } printf("  %s: %ld writes, %ld while the picture is shown\n", nm[i], all, vis); }
	t->final();
	fclose(au); if (ch) fclose(ch); fclose(lg); fclose(ix); pclose(rw); pclose(rm);
}
