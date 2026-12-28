// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it
//   script=<file>   "frame port mask value", the same file as for MAME
//   part=main|sound only one half, sound takes the commands from MAME's log
//   dsw1=<hex> dsw2=<hex> flip=1 hadj= vadj=   shot=<n,n,..|every:n> maz=1 also MAME's   wav=1   as=<0|1> video chip as in MAME
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vsfkick_board.h"
#include "Vsfkick_board___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <deque>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#include <signal.h>
#include <sys/time.h>
#include <ucontext.h>
static std::vector<unsigned long> pcs; static void onprof(int, siginfo_t *, void *u) { if (pcs.size() < pcs.capacity()) pcs.push_back(((ucontext_t *)u)->uc_mcontext.gregs[REG_RIP]); }
#define B(x) r->sfkick_board__DOT__##x
static const int RADD = -1;     // it counts on once before it is read
#define V(x) r->sfkick_board__DOT__vdp__DOT__##x
typedef unsigned char u8; typedef unsigned short u16; typedef long long ll;
struct Ev { ll c; unsigned a, d; };
// The two writes to port 99 become one event; choosing the status register (R15) is left out, the program does that
// again and again while it waits for a command, and how often depends on a few cycles
struct Pair { bool second = false; unsigned first = 0; bool operator()(unsigned &a, unsigned &d) { if (a != 0x99) return true; if (!second) { second = true; first = d; return false; } second = false; if (d == 0x8f) return false; a = 0x9900 | d; d = first; return true; } };
static const int W = 256, H = 212, N = W * H;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0x38000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = num("as", cmp);
	std::deque<unsigned> mq; long nq = 0, nqbad = 0; std::deque<Ev> mm, mp2, ms, ml; std::deque<std::pair<unsigned, unsigned>> mR; long nr = 0, nrbad = 0; std::vector<ll> mf; FILE *mp = 0, *mr = 0, *mv = 0; long VR = num("vr", 60);
	Pair pa, pb; std::map<size_t, long> lm, lo;    // how often the program looks at the status, for each picture
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { char t; ll c; unsigned a, d; if (sscanf(s.c_str(), "%c %lld %x %x", &t, &c, &a, &d) != 4) continue; if (t == 'm' && a == 0x99 && d == 0x8f) lm[mf.size()]++; if (t == 'q') { mq.push_back(a); continue; } if (t == 'r') { mR.push_back({a, d}); continue; } if (t == 'm') { unsigned A = a, D = d; if (pa(A, D)) ((A & 0xf8) == 0x98 || A > 0xff ? mm : mp2).push_back({c, A, D}); if ((a & 0xf8) == 0xa0) ml.push_back({c, a, d}); } else if (t == 's') { if (a == 4 || a == 5) ms.push_back({c, a, d}); } else mf.push_back(c); }
		if (num("pix", 1)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r"); mv = popen(("gzip -dc " + o["mame"] + "/vram.gz").c_str(), "r");
	}
	size_t nmm = mm.size() + mp2.size(), nms = ms.size();
	struct S { std::string p; unsigned k; int v; }; std::multimap<long, S> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> std::dec >> v) sc.insert({fr, {n, k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto want = [&](long k) { return shots.count(k) || (every && k % every == 0); };
	auto *t = new Vsfkick_board; auto *r = t->rootp;
	bool pm = o["part"] != "sound", ps = o["part"] != "main";
#ifdef REALCLK      // the source just as Quartus gets it, slow
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
#else
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->snd_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c && pm; t->snd_clk = c && ps; t->eval(); };
#endif
	u8 in0 = 0xff, in1 = 0xff, dial = 0xff;
	t->as_mame = as; t->flip = num("flip", 0); t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->short_mode = num("short", 0) & 3;      // short=9 with jitter: changes too
	 t->pause = 0; t->reset = 1;
	t->in_dsw1 = num("dsw1", 0xbf, 16); t->in_dsw2 = num("dsw2", 0x3b, 16); t->in_0 = in0; t->in_1 = in1; t->in_dial = dial;
	for (int i = 0; i < 0x30000; i++) B(rom_main__DOT__mem)[i] = rom[i];
	for (int i = 0; i < 0x8000; i++) B(sound_rom__DOT__mem)[i] = rom[0x30000 + i];
	t->rom_wr = 0; for (long i = 0; i < num("rst", 8); i++) tick();
	t->reset = 0; V(h) = num("phase", 0);
	auto &ram = B(ram__DOT__mem); auto &vram = V(vram__DOT__mem);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0;
	FILE *tr = num("trace", 0) ? fopen((p + ".log2").c_str(), "w") : 0;
	long ndif = 0; auto note = [&](const char *fmt, auto... a) { if (ndif++ < 3000) fprintf(dif, fmt, a...); };
	ll clk = 0, T = 0, acc = 0; const ll CLK = 42954544;
	long wm = 0, ws = 0, wmbad = 0, wsbad = 0; std::map<ll, long> hm, hs;
	long fr = 0, ramok = 0, rambad = 0, ramst = 0, nmem = 0, vrok = 0, vrbad = 0, picok = 0, picbad = 0, picframes = 0, worst = 0, badsize = 0; ll dotsbad = 0;
	std::vector<u8> mram(16384), mvr(131072); std::vector<u16> img, last(N), before(N), mimg(N); bool havelast = false; int npic = 0;
	std::map<unsigned, long> open_r, unsup, regs; long clash = 0, othermode = 0, lostacc = 0; ll cmds = 0, cmdt = 0, cmdt0 = 0; bool pce = 0; int peak = 0, fmin = 0, fmax = 0, pmax = 0;
	std::map<unsigned, ll> cmdtime, cmdn; unsigned curcmd = 0;
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; if (s.p == "DIAL") continue; u8 &w = s.p == "IN0" ? in0 : in1; w = s.v ? w & ~s.k : w | s.k; } q = sc.equal_range(k + 1); for (auto i = q.first; i != q.second; ++i) if (i->second.p == "DIAL") dial = i->second.v; t->in_0 = in0; t->in_1 = in1; t->in_dial = dial; };
	auto ppm = [&](const std::string &n, const std::vector<u16> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n%d %d\n255\n", H, W); for (int x = 0; x < W; x++) for (int y = H - 1; y >= 0; y--) { unsigned c = m[y * W + x]; auto e = [](unsigned v) { return (u8)(v << 5 | v << 2 | v >> 1); }; u8 b[3] = {e(c >> 6 & 7), e(c >> 3 & 7), e(c & 7)}; fwrite(b, 1, 3, g); } fclose(g); };
	ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0;
	long stuck = 0; size_t nf = 0;        // pictures of MAME used, by time
	// sums=1: for each picture a number made of the dots, of the memories and of all writes with their time, to compare two runs
	FILE *sum = num("sums", 0) ? fopen((p + ".sums").c_str(), "w") : 0; ll heldt = 0, npause = 0; unsigned long hw = 1469598103934665603UL;
	auto mix = [](unsigned long h, unsigned long x) { return (h ^ x) * 1099511628211UL; };
	// pauses=<seed>: at random times, also in the middle of a picture, 1 to 40 pictures long;  sweep=1: all 256 CRT positions
	unsigned rs = num("pauses", 0); auto rnd = [&]() { rs = rs * 1664525u + 1013904223u; return rs >> 8; }; ll nextp = rs ? 2000000 : -1, allt = 0;
	bool sweep = num("sweep", 0); long syncbad = 0, synclines = 0; int adjnow = 0, settle = 0;
	const ll FR0 = 1368LL * 239, FRP = 1368LL * 262; bool rdold = false, m1old = false;
	if (num("prof", 0)) { pcs.reserve(100000); struct sigaction a = {}; a.sa_sigaction = onprof; a.sa_flags = SA_SIGINFO | SA_RESTART; sigaction(SIGPROF, &a, 0); itimerval v = {{0, 2000}, {0, 2000}}; setitimer(ITIMER_PROF, &v, 0); }
	long into = 0;      // commands started while another one was running
	// stage=1: the picture as MiSTer's video stage reads it, compared with ours;  jitter=<n>: n changes of the CRT position at random moments
	bool stage = num("stage", 0), sce = 0, sH = 1, sV = 1, sVo = 1; u16 sR = 0; std::vector<u16> simg; long sbad = 0, sok = 0, sdiff = 0;
	long jit = num("jitter", 0), jits = 0; ll jt = 0, jn = 1000000; if (jit) rs = 4711; std::map<ll, long> jw, jp, jvw, jvp;
	long peek = num("peek", 0); std::string peeks;      // peek=<picture>: the bytes where the game keeps its switches, then and at the end
	// coins=<hex mask of IN1> coinn=<presses>: random presses;  longpause=<n>: the n-th pause lasts 12 s;  pgap=<clocks between pauses, at most>
	unsigned cmask = num("coins", 0, 16), crs = num("seed", 99); auto crnd = [&]() { crs = crs * 1664525u + 1013904223u; return (ll)(crs >> 1); };
	ll cw = 0, cnext = 42954544, cshort = 1LL << 60, clong = 0; long ncoin = 0, cmax = num("coinn", 60), cpause = 0, pcoin = 0, longp = num("longpause", 0); ll pgap = num("pgap", 60000000); bool cdown = false;
	std::map<long, long> dw, d0, d1; long clast = 0, chs = 0; bool php = false;     // stage: clocks between dots, from the line sync to the first dot and to the end of the last
	std::vector<long> w53s;
	bool watch = num("watch", 0), wb1 = 0, wb2 = 0, wa1 = 0, wa2 = 0, wf = 0, wy = 0, wack = 0, yack = 0; long wrm = 0, wrs = 0, wset = 0, wacks = 0, wlost = 0, yset = 0, yacks = 0, ylost = 0, w53 = 0, wym = 0; ll wlast = 0; std::vector<std::pair<ll, ll>> wgap;
	// tie=1: when the program is 1 to 199 cycles before MAME at a write, it waits for that long. A wait loop ends at another
	// place of the loop now and then, and the game loses an interrupt that comes a few cycles later (A893 to A8E8)
	bool tie = num("tie", 0); ll tied = 0, ntied = 0, tiedt = 0;
	// pca=<time> pcb=<time>: every instruction between two times
	ll pca = num("pca", 0), pcb = num("pcb", 0); FILE *pcf = pcb ? fopen((p + ".pcs").c_str(), "w") : 0; bool m1n = 0, pfl = 0;
	while (fr < frames) {
		// what the processors did in the last clock
		bool ce = B(ce);
		if (sum && B(iow)) hw = mix(mix(hw, T), (B(ma) & 255) << 8 | B(mdo)); if (sum && B(w_ym)) hw = mix(mix(hw, T), 1 << 16 | (B(sa) & 255) << 8 | B(sdo));
		if (B(iow)) {
			if (tr) fprintf(tr, "m %lld %02x %02x\n", T, B(ma) & 255, B(mdo));     // like MAME's log
			if ((B(ma) & 255) == 0x99 && B(mdo) == 0x8f) lo[nf]++;
			unsigned a = B(ma) & 255, d = B(mdo);
			if ((a & 0xfc) == 0x98 || (a & 0xf8) == 0xa0 || (a & 0xfc) == 0xa8) if (pb(a, d)) {
				// the video chip and the port chip are compared one by one: an interrupt can fall just before or after a write of the program
				auto &q = (a & 0xf8) == 0x98 || a > 0xff ? mm : mp2;
				if (cmp) { if (q.empty()) { if (nf < mf.size()) note("write %02x %02x not in MAME\n", a, d); } else { Ev e = q.front(); q.pop_front(); if (e.a != a || e.d != d) { wmbad++; note("main write %ld frame %ld ours %lld %02x %02x MAME %lld %02x %02x\n", wm, fr, T / 6, a, d, e.c / 6, e.a, e.d); } else { ll q = (T - e.c) / 6; hm[q]++; if (tie && e.c - T >= 6 && q > -200 && T >= tied) { tied = e.c + 9; ntied++; tiedt -= q; } } } }
				wm++;
			}
		}
		if (B(w_ym)) {
			unsigned a = B(sa) & 255, d = B(sdo);
			if (cmp) { if (!ms.empty()) { Ev e = ms.front(); ms.pop_front(); if (e.a != a || e.d != d) { wsbad++; note("sound write %ld frame %ld ours %lld %02x %02x MAME %lld %02x %02x\n", ws, fr, T / 6, a, d, e.c / 6, e.a, e.d); } else hs[(T - e.c) / 6]++; } }
			ws++;
		}
		bool rdn = !B(m_mreq_n) && !B(m_rd_n); if (rdn && !rdold && !B(rom_on) && !B(ram_on)) open_r[B(slot) << 8 | B(ma) >> 8]++; rdold = rdn;
		// the random number routine: R as it was in MAME
		bool m1 = !B(m_m1_n); if (m1 && !m1old && B(slot) == 0 && !mR.empty()) {
			if (B(ma) == 0xb784) r->sfkick_board__DOT__main_cpu__DOT__u0__DOT__refresh_q = (mR.front().first + RADD) & 127;
			if (B(ma) == 0xb78c) { nr++; if (ram[0x1028] != mR.front().second) { nrbad++; note("random %ld frame %ld ours %02x MAME %02x\n", nr, fr, ram[0x1028], mR.front().second); } mR.pop_front(); }
		} m1old = m1;
		if (pcf) { ll u = T / 1; if (u > pca && u < pcb && (m1n != !B(m_m1_n) || (B(ior) && (B(ma) & 255) == 0x99) || pfl != V(f_flag))) fprintf(pcf, "%lld %d:%04x m1 %d f %d int %d r15 %d read %d\n", u, B(slot), B(ma), !B(m_m1_n), V(f_flag), !B(vdp_int_n), V(r)[15], B(ior)); m1n = !B(m_m1_n); pfl = V(f_flag); }
		if (!pm) while (!ml.empty() && T >= ml.front().c) { B(latch) = ml.front().d; ml.pop_front(); }
		if (watch) {     // restarts, interrupts that nobody took, and how long the sound chip gets no write
			bool a1 = !B(m_m1_n) && !B(m_iorq_n), a2 = !B(s_m1_n) && !B(s_iorq_n), b1 = !B(m_m1_n) && B(m_iorq_n), b2 = !B(s_m1_n) && B(s_iorq_n), f = V(f_flag), y = !B(ym_int_n);
			while (fr / 1500 >= (long)w53s.size()) w53s.push_back(w53);     // pulses on port AA at every 1500th picture
			if (b1 && !wb1 && B(ma) == 0 && B(slot) == 0) wrm++; if (b2 && !wb2 && B(sa) == 0) wrs++;
			if (f && !wf) { wset++; wack = false; } if (a1 && !wa1) { wacks++; wack = true; } if (!f && wf && !wack) { wlost++; if (wlost <= 400) note("interrupt lost at picture %ld\n", fr); }
			if (y && !wy) { yset++; yack = false; } if (a2 && !wa2) { yacks++; yack = true; } if (!y && wy && !yack) ylost++;
			if (B(iow) && (B(ma) & 255) == 0xaa && B(mdo) == 0x53) w53++;
			if (B(w_ym)) { if (wlast) { ll g = T - wlast; if (g > 21477) wgap.push_back({g, wlast}); } wlast = T; wym++; }
			wb1 = b1; wb2 = b2; wa1 = a1; wa2 = a2; wf = f; wy = y;
		}
		if (V(unsupported)) unsup[V(w_val)]++;
		if (V(w_reg)) { unsigned n = V(w_num); if (n < 24) regs[n << 8 | V(w_val)]++; if (n == 46) { curcmd = V(w_val); if (V(ce_flag)) { into++; note("command %02x frame %ld started while one was running\n", V(w_val), fr); } } }
		if (V(fly) && V(dst_s)) clash++;
		if ((V(wr) || V(rd)) && V(port) == 0 && V(cpu_req)) lostacc++;
		if (V(ce_flag) && !pce) { cmds++; cmdt0 = T; } if (!V(ce_flag) && pce) { cmdt += T - cmdt0; cmdtime[curcmd] += T - cmdt0; cmdn[curcmd]++; } pce = V(ce_flag);
		if (V(disp_now) && !V(mode_g4) && !V(mode_g1)) othermode++;
		if (ce && B(held)) { stuck = 0; heldt++; } else if (ce) { T++; stuck = 0; } else if (++stuck > 100000) { fprintf(stderr, "stuck: T %lld frame %ld h %d v %d draw %d cpu_req %d command %d state %d\n", T, fr, V(h), V(v), V(dst_s), V(cpu_req), V(ce_flag), V(cst)); break; }
		// end of a picture, at the time MAME says or where it should be
		ll due = cmp && nf < mf.size() ? mf[nf] : FR0 + FRP * (ll)nf;
		if (ce && T >= due) {
			long k = nf++;
			if (cmp && k < (long)mf.size()) {
				if (pm && mr && fread(mram.data(), 1, 16384, mr) == 16384) {
					long b = 0; bool st = false; for (int i = 0; i < 16384; i++) if (ram[i] != mram[i]) { if ((i & 0x3f00) == 0x3000) st = true; else if (b++ < 6 && nmem++ < 300) note("memory frame %ld %04x ours %02x MAME %02x\n", k, 0xc000 + i, ram[i], mram[i]); }
					b ? rambad++ : st ? ramst++ : ramok++;
				}
				if (pm && k % VR == 0 && mv && fread(mvr.data(), 1, 131072, mv) == 131072) {
					long b = 0; for (int i = 0; i < 131072; i++) if (vram[i] != mvr[i]) { if (b++ < 6) note("video memory frame %ld %05x ours %02x MAME %02x\n", k, i, vram[i], mvr[i]); }
					b ? vrbad++ : vrok++;
				}
				if (pm && mp && fread(mimg.data(), 2, N, mp) == (size_t)N) {
					if (num("maz", 0) && want(k)) ppm(p + "_m" + std::to_string(k) + ".ppm", mimg);
					if (npic > 1) {
						long b = 0; int fx = -1, fy = -1; for (int i = 0; i < N; i++) if (before[i] != mimg[i]) { b++; if (fx < 0) { fx = i % W; fy = i / W; } }
						picframes++; if (b) { picbad++; dotsbad += b; worst = std::max(worst, b); note("picture %ld: %ld dots differ, first x %d y %d ours %03o MAME %03o\n", k, b, fx, fy, before[fy * W + fx], mimg[fy * W + fx]); } else picok++;
					}
				}
			}
			if (sum) {
				unsigned long a = 1, b = 1, c = 1; for (auto x : last) a = mix(a, x); auto *q = (const unsigned long *)&vram[0]; for (int i = 0; i < 16384; i++) b = mix(b, q[i]); q = (const unsigned long *)&ram[0]; for (int i = 0; i < 2048; i++) c = mix(c, q[i]);
				fprintf(sum, "%ld %016lx %016lx %016lx %016lx\n", k, a, b, c, hw);
			}
			if (sweep && fr % 3 == 2) { adjnow++; t->h_adj = adjnow & 15; t->v_adj = adjnow >> 4 & 15; settle = 2; } else if (settle) settle--;
			if (peek && (k == peek || k == frames - 2)) { peeks += "switch memory at picture " + std::to_string(k) + ":"; for (unsigned q : {0xd109, 0xd10d, 0xd12b, 0xd12c, 0xd143, 0xd144, 0xd147, 0xd14c, 0xd150, 0xd158, 0xd15a, 0xd15b, 0xd15c}) { char b[24]; snprintf(b, 24, " %04x=%02x", q, ram[q - 0xc000]); peeks += b; } peeks += "\n"; }
			if (havelast && want(k)) ppm(p + "_" + std::to_string(k) + ".ppm", cmp ? before : last);
			apply(k - 1);     // MAME gives a button to the program one picture later, the dial at once
			fr++;
			if (fr % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
		}
#ifndef REALCLK
		bool q2 = cmp && B(ior) && (B(ma) & 255) == 0x99 && V(r)[15] == 2 && !mq.empty();
		t->vdp_given = q2 ? 4 | (mq.front() >> 5 & 2) | (mq.front() & 1) : 0;
		if (q2) { nq++; if ((mq.front() & 0x41) != (V(ce_flag) | V(vr) << 6)) nqbad++; mq.pop_front(); }
#endif
		if (nextp >= 0 && ++allt >= nextp) {
			t->pause = !t->pause; if (t->pause) { npause++; if (((in1 & t->in_1) & 0x88) != 0x88) pcoin++; }
			nextp = allt + (t->pause ? (npause == longp ? 12LL * CLK : 700000 + rnd() % 28000000) : pgap / 20 + rnd() % pgap); }
		if (cmask && fr >= 540) {     // after the start of the game; coin presses of 0.02 to 2 s at random moments, also in a pause
			if (++cw >= cnext && ncoin < cmax) { cdown = !cdown; if (cdown) { ncoin++; if (B(held)) cpause++; note("coin %ld at picture %ld%s, credits %02x\n", ncoin, fr, B(held) ? " in a pause" : "", ram[0x1109]); ll len = CLK / 50 + (crnd() & 1 ? crnd() % (CLK / 5) : crnd() % (CLK * 99 / 50)); cshort = std::min(cshort, len); clong = std::max(clong, len); cnext = cw + len; } else cnext = cw + CLK / 20 + crnd() % (CLK / 2); }
			else if (cdown && cw >= cnext) cdown = false;
			if (cdown) t->in_1 = in1 & ~cmask; else t->in_1 = in1;
		}
#ifndef REALCLK
		t->main_wait = tie && T < tied;
#endif
		if (stage) {     // what MiSTer's arcade_video does with the values that are there before the clock edge
			bool c = t->ce_pix; if (!sce && c) { bool h0 = sH; sR = t->rgb; sH = t->hblank; if (h0 && !sH) sV = t->vblank;
				if (!sH && !sV) simg.push_back(sR); if (sV && !sVo) { if (simg.size() != (size_t)N) { if (fr > 1) sbad++; } else { if (t->flip) std::reverse(simg.begin(), simg.end()); if (fr > 2) (simg == last ? sok : sdiff)++; } simg.clear(); } sVo = sV; }
			sce = c; }
		if (jit && ++jt >= jn && jits < jit) { if (num("short", 0) == 9) t->short_mode = rnd() % 3; t->h_adj = rnd() & 15; t->v_adj = rnd() & 15; jits++; jn = jt + 200 + rnd() % (jits % 4 == 0 ? 3000 : 700000); }
		tick(); clk++;
		int s = (short)t->audio; peak = std::max(peak, abs(s)); int q = (short)B(fm); fmin = std::min(fmin, q); fmax = std::max(fmax, q); pmax = std::max<int>(pmax, B(psg));
		if (au && ce && (acc += 48000) >= CLK / 2) { acc -= CLK / 2; short z = s; fwrite(&z, 2, 1, au); }
		if (stage) { if (t->hsync && !php) chs = clk; php = t->hsync; if (t->ce_pix && fr > 2 && !t->vblank) { if (!t->hblank) { if (clast) dw[clk - clast]++; else d0[clk - chs]++; clast = clk; } else if (clast) { dw[clk - clast]++; d1[clk - chs]++; clast = 0; } } }
		if (!t->ce_pix) continue;
		bool hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync;
		if (hb && !phb) hbs = T; phb = hb;
		if (jit && fr > 2) { if (hsy && !phs) jp[T - hs0]++; if (!hsy && phs) jw[T - hs0]++; if (vsy && !pvs) jvp[T - vs0]++; if (!vsy && pvs) jvw[T - vs0]++; }
		if (hsy && !phs) { hsp = T - hs0; hs0 = T; hf = T - hbs; if (sweep && !settle && fr > 2) { synclines++; if (hsp != 1368 || hsw != 100) syncbad++; } } if (!hsy && phs) hsw = T - hs0;
		if (vsy && !pvs) { vsp = T - vs0; vs0 = T; } if (!vsy && pvs) { vsw = T - vs0; if (sweep && !settle && fr > 2 && (vsw != 3 * 1368 || vsp != 262 * 1368)) syncbad++; } phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(t->rgb); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != (size_t)N) { if (fr > 1) badsize++; }
			else { if (t->flip) std::reverse(img.begin(), img.end()); before = last; last = img; havelast = true; npic++; }
			img.clear();
		}
		pvb = vbl;
	}
	auto spread = [&](std::map<ll, long> &h) { ll n = 0; for (auto &x : h) n += x.second; if (!n) return std::string("none"); std::ostringstream s; s << h.begin()->first << " to " << h.rbegin()->first << " cycles"; ll in = 0; for (auto &x : h) if (std::llabs(x.first) <= 60) in += x.second; s << ", " << in << " of " << n << " within 60"; return s.str(); };
	const double C = 21477272.;
	fprintf(res, "pictures %ld, %.1f s, switches %02x %02x, video chip as %s\n", fr, T / C, t->in_dsw1, t->in_dsw2, as ? "MAME" : "on the board");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", C / 1000. / hsp, hsw * 1e6 / C, hf * 1e6 / C, C / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	if (sweep) fprintf(res, "CRT positions %d, lines %ld, line, line sync, picture or picture sync of another length %ld\n", adjnow, synclines, syncbad);
	if (stage) fprintf(res, "read before the clock edge as MiSTer does: %ld pictures the same, %ld different, %ld not 256 x 212\n", sok, sdiff, sbad);
	if (stage) { auto q = [&](const char *n, std::map<long, long> &m) { fprintf(res, "%s:", n); int k = 0; for (auto &x : m) if (k++ < 40) fprintf(res, " %ld x%ld", x.first, x.second); fprintf(res, "\n"); };
		q("clocks of a dot", dw); q("clocks from the line sync to the first dot", d0); q("clocks from the line sync to the end of the last dot", d1); }
	if (jit) { fprintf(res, "CRT position changed %ld times at random moments\n", jits); auto q = [&](const char *n, std::map<ll, long> &m) { fprintf(res, "  %s:", n); long k = 0; for (auto &x : m) if (k++ < 40) fprintf(res, " %lld x%ld", x.first, x.second); fprintf(res, "\n"); };
		q("line sync, clocks", jw); q("line, clocks", jp); q("picture sync, clocks", jvw); q("picture, clocks", jvp); }
	if (npause) fprintf(res, "pauses that began while a coin was pressed %ld\n", pcoin);
	if (cmask) fprintf(res, "coin presses %ld (mask %02x), %.3f to %.3f s, %ld of them began in a pause; credits in the game %02x\n", ncoin, cmask, cshort / 42954544., clong / 42954544., cpause, ram[0x1109]);
	if (watch) {
		fprintf(res, "starts at address 0: main %ld, sound %ld\n", wrm, wrs);
		fprintf(res, "picture interrupts %ld, taken %ld, lost to the game %ld, pulses on port AA %ld\n", wset, wacks, wlost, w53);
		fprintf(res, "sound interrupts %ld, taken %ld, lost %ld\n", yset, yacks, ylost);
		w53s.push_back(w53); fprintf(res, "pulses in every 1500 pictures:"); for (size_t i = 1; i < w53s.size(); i++) fprintf(res, " %ld", w53s[i] - w53s[i - 1]); fprintf(res, "\n");
		std::sort(wgap.rbegin(), wgap.rend()); fprintf(res, "sound chip writes %ld, pauses over 1 ms %zu, longest (ms at s):", wym, wgap.size()); for (size_t i = 0; i < wgap.size() && i < 12; i++) fprintf(res, " %.2f at %.1f", wgap[i].first / 21477.272, wgap[i].second / 21477272.); fprintf(res, "\n");
	}
	if (peek) fprintf(res, "%s", peeks.c_str());
	if (npause) fprintf(res, "pauses %lld, together %.1f s\n", npause, heldt / C);
	fprintf(res, "sound peak %d of 32767, FM %d to %d, three tones up to %d\n", peak, fmin, fmax, pmax);
	fprintf(res, "commands %lld, busy %.1f %% of the time;", cmds, 100. * cmdt / T); for (auto &x : cmdtime) fprintf(res, " %02x: %lld, mean %.0f us;", x.first, cmdn[x.first], x.second * 1e6 / C / std::max(1LL, cmdn[x.first])); fprintf(res, "\n");
	fprintf(res, "commands not built: %zu kinds", unsup.size()); for (auto &x : unsup) fprintf(res, " %02x:%ld", x.first, x.second);
	fprintf(res, "; shown in another mode: %ld; sprites late: %ld; accesses too close: %ld; commands started into a running one: %ld\n", othermode, clash, lostacc, into);
	if (cmp) {
		fprintf(res, "main writes %ld of %zu, different %ld, time %s\n", wm, nmm, wmbad, spread(hm).c_str());
		{ long fb = 0, sum = 0, first = -1, tot = 0; for (size_t i = 0; i < nf; i++) { long x = lo[i] - lm[i]; tot += lm[i]; if (x) { fb++; sum += std::labs(x); if (first < 0) first = i; note("status loops frame %zu ours %ld MAME %ld\n", i, lo[i], lm[i]); } } fprintf(res, "status loops %ld in MAME, frames with another number %ld, first %ld, sum of the differences %ld\n", tot, fb, first, sum); }
		{ std::vector<std::pair<long, ll>> z; for (auto &x : hm) z.push_back({x.second, x.first}); std::sort(z.rbegin(), z.rend()); fprintf(res, "most frequent time differences:"); for (size_t i = 0; i < z.size() && i < 14; i++) fprintf(res, " %lld:%ld", z[i].second, z[i].first); fprintf(res, "\n"); }
		fprintf(res, "looks at the bits for blank and busy %ld, left %zu, own answer another %ld\n", nq, mq.size(), nqbad);
		if (tie) fprintf(res, "waits to keep the times of MAME %lld, together %lld cycles\n", ntied, tiedt);
		fprintf(res, "random numbers taken %ld, left %zu, not as in MAME %ld\n", nr, mR.size(), nrbad);
		fprintf(res, "sound chip writes %ld of %zu, different %ld, time %s\n", ws, nms, wsbad, spread(hs).c_str());
		fprintf(res, "memory at each picture: equal %ld, only the stack (F000-F0FF) different %ld, different %ld; video memory: equal %ld, different %ld\n", ramok, ramst, rambad, vrok, vrbad);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots\n", picok, picframes, picbad, worst, dotsbad);
	}
	if (num("more", 0)) { fprintf(res, "open bus:"); for (auto &x : open_r) fprintf(res, " %d:%02x:%ld", x.first >> 8, x.first & 255, x.second); fprintf(res, "\nregisters:"); for (auto &x : regs) if (x.second < 100000) fprintf(res, " R%d=%02x:%ld", x.first >> 8, x.first & 255, x.second); fprintf(res, "\n"); }
	if (num("prof", 0)) { itimerval v = {}; setitimer(ITIMER_PROF, &v, 0); FILE *g = fopen((p + ".pc").c_str(), "w"); for (auto x : pcs) fprintf(g, "%lx\n", x); fclose(g); }
	fclose(res); fclose(dif); if (tr) fclose(tr); if (pcf) fclose(pcf); if (sum) fclose(sum); if (au) fclose(au); return 0;
}
