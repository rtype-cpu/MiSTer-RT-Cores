// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it
//   script=<file>   "frame port mask value", the same file as for MAME
//   model=1        with tb_board: each picture against one worked out here from the video memory and the registers
//   poke=<n>       from picture n on random sideways scroll, page, line and colour mode for every picture (sprites off), with model=1
//   pause=<n>      pause pressed and let go at random, <n> is the seed; the program's time stands still meanwhile. log=1 sum of all writes with their
//                  program cycle, the memories and the interrupts every 300 pictures (the same with and without pauses)
//   wlog=1         every port write to <prefix>.w: cycle, port, value, address of the instruction, 1 in an interrupt; dump=<n,n..> 64 KB as the program sees them to <prefix>.ram
//   pos=1          another H and V Position for every picture, all 256
//   sexy=1   dsw=<hex> p1=<hex> p2=<hex> (values at rest)   flip=1 hadj= vadj=   shot=<n,n,..|every:n> maz=1 also MAME's   wav=1   as=<0|1> video chip as in MAME
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vtop.h"
#include "Vtop___024root.h"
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
#define B(x) r->top__DOT__board__DOT__##x
#define V(x) r->top__DOT__board__DOT__vdp__DOT__##x
typedef unsigned char u8; typedef unsigned short u16; typedef long long ll;
struct Px { u8 c[3]; bool operator!=(const Px &o) const { return c[0] != o.c[0] || c[1] != o.c[1] || c[2] != o.c[2]; } };
struct Ev { ll c; unsigned a, d; };
static const int W = 256, H = 212, N = W * H;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0x200000, 0); FILE *f = fopen(argv[1], "rb"); if (!f) return 2; size_t rlen = fread(rom.data(), 1, rom.size(), f); fclose(f);
	// norand=2: ld a,b; rrca; add a,c; dec a in place of ld a,r; add a,c; add a,b, a row of numbers without the refresh register: with the fixed value the
	// games mix the tiles of the second stage for ever
	// norand=1: the programs take their random numbers from the refresh register, a few cycles decide; ld a,r -> ld a,5D, NORAND=1 for MAME
	if (num("norand", 0)) for (int i : num("sexy", 0) ? std::vector<int>{0x1588} : std::vector<int>{0x12076, 0x16076}) { if (rom[i] != 0xed || rom[i + 1] != 0x5f) return 3; if (num("norand", 0) == 2) { const u8 z[4] = {0x78, 0x0f, 0x81, 0x3d}; if (rom[i + 2] != 0x81 || rom[i + 3] != 0x80) return 3; for (int j = 0; j < 4; j++) rom[i + j] = z[j]; } else { rom[i] = 0x3e; rom[i + 1] = 0x5d; } }
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = AS_MAME;
	// The two writes to the register port become one event; choosing the status register is left out: the programs do it in
	// every round of their waiting loops, and one round more or less depends on single cycles
	struct Pair { unsigned port; bool have = false; unsigned first = 0; Ev e; long polls = 0;
		bool add(ll c, unsigned a, unsigned d) { if (a != port) { e = {c, a, d}; return true; } if (!have) { have = true; first = d; return false; } have = false; if (d == 0x8f) { polls++; return false; } e = {c, a, d << 8 | first}; return true; } };
	Pair pm, po; pm.port = po.port = num("sexy", 0) ? 0xf1 : 0x99;
	std::deque<Ev> mm; std::vector<ll> mf; FILE *mp = 0, *mr = 0, *mv = 0; long VR = num("vr", 60);
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { char t; ll c; unsigned a, d; if (sscanf(s.c_str(), "%c %lld %x %x", &t, &c, &a, &d) != 4) continue; if (t == 'w') { if (pm.add(c, a, d)) mm.push_back(pm.e); } else mf.push_back(c); }
		if (num("pix", 1)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r"); mv = popen(("gzip -dc " + o["mame"] + "/vram.gz").c_str(), "r");
	}
	size_t nmm = mm.size();
	struct S { std::string p; unsigned k; int v; }; std::multimap<long, S> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> std::dec >> v) sc.insert({fr, {n, k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto want = [&](long k) { return shots.count(k) || (every && k % every == 0); };
	auto *t = new Vtop; auto *r = t->rootp;
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	const bool sexy = num("sexy", 0); u8 in0 = num("p1", 0xff, 16), in1 = num("p2", 0xff, 16), dsw = num("dsw", 0xbf, 16);
	t->flip = num("flip", 0); t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->reset = 1;
	t->sexy = sexy; t->in_dsw = dsw; t->in_p1 = in0; t->in_p2 = in1; auto put = [&]() { t->set = 0; t->eval(); t->set = 1; t->eval(); }; for (size_t i = 0; i < rom.size(); i++) r->top__DOT__rom[i] = rom[i]; put(); for (int i = 0; i < 16; i++) tick();
#ifdef STORE
	while (!t->rom_ready) tick();
#endif
	t->reset = 0; put(); V(h) = num("phase", as ? 8 : 0);   // where the chip is in its line when the processor starts, as in MAME
	auto &ram = B(ram__DOT__mem); auto &v0 = V(vram__DOT__mem0); auto &v1 = V(vram__DOT__mem1);
	auto vram = [&](int i) -> u8 { return i >> 16 ? v1[i & 65535] : v0[i & 65535]; };
	// the memory as the processor sees it, worked out from the registers a second time
	const u8 open = as ? 0 : 0xff; auto romb = [&](unsigned a) { return a < rlen ? rom[a] : open; };
	auto view = [&](unsigned a) -> u8 {
		unsigned p = a >> 14, l = a & 0x3fff;
		if (!sexy) {
			if (a == 0xffff) return ~B(sub)[B(slots) >> 6];
			unsigned sl = B(slots) >> (2 * p) & 3, su = B(sub)[0] >> (2 * p) & 3;
			if (sl == 0) return su == 1 && (!as || p == 2) ? rom[a] : as || su == 2 ? ram[a] : open;
			if (sl == 2) return p == 0 ? rom[0x10000 + l] : p == 1 ? rom[0x18000 + l] : open;
			if (sl == 3) return p == 1 ? romb(0x24000 + B(bank) * 0x8000 + l) : p == 2 ? romb(0x20000 + B(bank) * 0x8000 + l) : open;
			return open;
		}
		unsigned n = B(num)[p], k = B(kind)[p];
		if (k == 0) return n & 0x80 ? ram[(n & 7) << 14 | l] : romb(n << 14 | l);
		if (k == 0x82) return romb(0x20000 + (n << 14) + l);
		if (k == 0x80) return romb(0x120000 + (n << 14) + l);
		return open;
	};
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0;
	const long NOTES = num("notes", 60); std::map<std::string, long> ndif; auto note = [&](const char *fmt, auto... a) { if (ndif[fmt]++ < NOTES) { fprintf(dif, fmt, a...); fflush(dif); } };
	const long STOP = num("stop", 500);   // port writes that differ before it gives up
	ll clk = 0, T = 0, acc = 0; const ll CLK = as ? 21477272 : 42954544;
	long wm = 0, wmbad = 0, wmord = 0, fmw = 0, hits = 0; std::map<ll, long> hm;
	long fr = 0, ramok = 0, rambad = 0, ramst = 0, vrok = 0, vrbad = 0, picok = 0, picbad = 0, picframes = 0, worst = 0, badsize = 0; ll dotsbad = 0;
	std::vector<u8> mram(65536), mvr(131072); std::vector<Px> img, last(N), last2(N), mimg(N); long lagok = 0; bool havelast = false;
	std::map<unsigned, long> open_r, unsup, regs; long clash = 0, othermode = 0, lostacc = 0; ll cmds = 0, cmdt = 0, cmdt0 = 0; bool pce = 0; int peak = 0;
	std::map<unsigned, ll> cmdtime, cmdn; unsigned curcmd = 0;
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; { u8 &w = s.p == "P1" ? in0 : s.p == "P2" ? in1 : dsw; w = s.v ? w & ~s.k : w | s.k; } } t->in_p1 = in0; t->in_p2 = in1; t->in_dsw = dsw; put(); };
	auto ppm = [&](const std::string &n, const std::vector<Px> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n%d %d\n255\n", H, W); for (int x = W - 1; x >= 0; x--) for (int y = 0; y < H; y++) fwrite(m[y * W + x].c, 1, 3, g); fclose(g); };
	// The picture worked out a second time, after openMSX: SCREEN 8, 10, 11 and 12, sprites in the YJK modes
	struct Snap { std::vector<u8> v; u8 r[28]; int pal[16]; }; Snap s0; bool snap = false; const bool model = num("model", 0); const long poke = num("poke", -1); long moda = 0, modb = 0; ll modn = 0; unsigned seed = 12345; std::map<unsigned, long> modes;
	auto take = [&](Snap &q) { q.v.resize(131072); for (int i = 0; i < 131072; i++) q.v[i] = vram(i); for (int i = 0; i < 28; i++) q.r[i] = V(r)[i]; for (int i = 0; i < 16; i++) q.pal[i] = V(pal)[i]; };
	auto paint = [&](const Snap &q, std::vector<int> &m) {
		m.assign(N, -1); const u8 *R = q.r; if ((R[0] & 14) != 14 || !(R[1] & 64)) return;
		bool yjk = R[25] & 8, yae = yjk && R[25] & 16, msk = R[25] & 2, two = R[25] & 1; auto e3 = [](int c) { return c << 5 | c << 2 | c >> 1; }; auto e5 = [](int c) { return c << 3 | c >> 2; }; auto cl = [](int c) { return c < 0 ? 0 : c > 31 ? 31 : c; };
		auto pal = [&](int c) { int z = q.pal[c]; return e3(z >> 6 & 7) << 16 | e3(z >> 3 & 7) << 8 | e3(z & 7); };
		auto fix = [&](int c) { int b = c & 3; b = b << 1 | (b == 3); return e3(c >> 2 & 7) << 16 | e3(c >> 5) << 8 | e3(b); };
		int border = yjk ? pal(R[7] & 15) : fix(R[7]);
		for (int y = 0; y < H; y++) {
			int l = (y + R[23]) & 255 & ((R[2] & 31) << 3 | 7); auto line = [&](int pg, int x) { return q.v[(x & 1) << 16 | pg << 15 | l << 7 | x >> 1]; };
			for (int x = 0; x < W; x++) {
				int fine = R[27] & 7; if (x < fine || (msk && x < 8)) { m[y * W + x] = border; continue; }
				int hs = 8 * (R[26] & 31), src = x - fine + hs, p1 = R[26] >> 5 & 1, pg = two ? (src < 256 ? p1 : p1 ^ 1) & (R[2] >> 5) : R[2] >> 5 & 1; src &= 255;
				int c = line(pg, src); if (!yjk) { m[y * W + x] = fix(c); continue; } if (yae && c & 8) { m[y * W + x] = pal(c >> 4); continue; }
				int g = src & ~3; int k = (line(pg, g) & 7) | (line(pg, g + 1) & 7) << 3, j = (line(pg, g + 2) & 7) | (line(pg, g + 3) & 7) << 3; if (k > 31) k -= 64; if (j > 31) j -= 64;
				int Y = c >> 3; m[y * W + x] = e5(cl(Y + j)) << 16 | e5(cl(Y + k)) << 8 | e5(cl((5 * Y - 2 * j - k + 2 + 400) / 4 - 100));
			}
			if (R[8] & 2) continue;
			auto at = [&](unsigned z) { return q.v[((z & 1) << 16 | z >> 1) & 0x1ffff]; }; unsigned sat = (R[11] & 3) << 15 | (R[5] & 0xfc) << 7 | 0x200, ct = sat - 0x200, pt = (R[6] & 63) << 11;
			int mag = R[1] & 1, big = R[1] & 2 ? 16 : 8, vl = (y + R[23]) & 255, seen = 0; struct Sp { int x; unsigned pat; u8 c; }; std::vector<Sp> sp;
			for (int i = 0; i < 32; i++) { int sy = at(sat + 4 * i); if (sy == 216) break; int d = (vl - sy - 1) & 255; if (d >= big << mag) continue; if (++seen > 8) break; d >>= mag; u8 c = at(ct + 16 * i + d); int nr = at(sat + 4 * i + 2); if (big == 16) nr &= 0xfc;
				unsigned pa = at(pt + 8 * nr + d) << 8 | (big == 16 ? at(pt + 8 * nr + 16 + d) : 0); sp.push_back({at(sat + 4 * i + 1) - (c & 128 ? 32 : 0), pa, c}); }
			for (int x = 0; x < W; x++) { int col = -1; for (auto &z : sp) { int d = x - z.x; bool on = d >= 0 && d < big << mag && z.pat >> (15 - (d >> mag)) & 1 && ((z.c & 15) || R[8] & 32); if (!(z.c & 64)) { if (col >= 0) break; if (on) col = z.c & 15; } else if (on && col >= 0) col |= z.c & 15; }
				if (col >= 0) m[y * W + x] = yjk ? pal(col) : -1; }
		}
	};
	ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0;
	long stuck = 0; size_t nf = 0;        // pictures of MAME used, by time
	ll held = 0, holds = 0; bool hold_old = false, int_old = true; long pseed = num("pause", 0), ints = 0; bool pausing = pseed; ll pnext = 21477272 / 2; const bool logs = num("log", 0); unsigned long long sum = 1469598103934665603ULL; std::string sums;
	auto mix = [&](unsigned long long x) { sum = (sum ^ x) * 1099511628211ULL; };
	const bool pos = num("pos", 0); long posok = 0, posbad = 0, over = 0, npulse = 0, narrow = 0, vlines = 0; long poscount = -2; bool posnew = false;
	const ll FR0 = 1368LL * 239, FRP = 1368LL * 262; bool rdold = false;
	FILE *wl = num("wlog", 0) ? fopen((p + ".w").c_str(), "w") : 0; bool m1old = false, mwold = false, inint = false; unsigned pcs = 0, ret = 0, wd[2] = {0, 0};
	std::set<long> dumps; { std::istringstream q(o["dump"]); std::string z; while (std::getline(q, z, ',')) dumps.insert(atol(z.c_str())); } FILE *du = dumps.size() ? fopen((p + ".ram").c_str(), "wb") : 0;
	while (fr < frames && wmbad < STOP) {
		// what the processors did in the last clock
		bool ce = B(ce);
		if (pausing && T >= pnext) { pseed = pseed * 1103515245 + 12345; long z = pseed >> 16 & 0x7fff; t->pause = !t->pause; pnext = T + (t->pause ? 1000 + z * 700 : 200000 + z * 1300); }
		if (B(hold)) { if (ce) held++; if (!hold_old) holds++; } hold_old = B(hold);
		{ bool in = V(int_n); if (!in && int_old) { ints++; if (logs) mix(T - held); } int_old = in; }
		if (logs && B(iow)) mix((T - held) << 16 ^ (B(ma) & 255) << 8 ^ B(mdo));
		if (wl) {
			bool m1 = !B(m1_n) && !B(rd_n) && !B(mreq_n), mw = !B(wr_n) && !B(mreq_n);
			if (m1 && !m1old) { pcs = B(ma); if (pcs == 0x38 && !inint) { inint = true; ret = wd[0] << 8 | wd[1]; } else if (inint && pcs == ret) inint = false; }
			if (mw && !mwold) { wd[0] = wd[1]; wd[1] = B(mdo); } m1old = m1; mwold = mw;
			if (B(iow)) fprintf(wl, "%lld %02x %02x %04x %d\n", T / 6, B(ma) & 255, B(mdo), pcs, inint);
		}
		if (B(iow)) {
			unsigned a = B(ma) & 255, d = B(mdo);
			{
				ll tw = T; bool ev = po.add(tw, a, d); if (ev) { d = po.e.d; } if (ev) {
				if (cmp) { if (mm.empty()) { if (nf < mf.size()) note("write %02x %02x not in MAME\n", a, d); } else { size_t at = 0; while (at < 400 && at < mm.size() && (mm[at].a != a || mm[at].d != d)) at++; if (at && at < 400 && at < mm.size()) wmord++; else at = 0;   /* an interrupt came a few instructions earlier or later */ Ev e = mm[at]; mm.erase(mm.begin() + at); if (e.a != a || e.d != d) { wmbad++; note("port write %ld frame %ld ours %lld %02x %04x MAME %lld %02x %04x\n", wm, fr, T / 6, a, d, e.c / 6, e.a, e.d); } else hm[(T - e.c) / 6]++; } }
				wm++; }
				 if ((a & 0xfe) == 0x7c) fmw++;
			}
		}
		bool rdn = !B(mreq_n) && !B(rd_n); if (rdn && !rdold && !B(rom_on) && !B(ram_on) && !B(at_ffff)) open_r[(sexy ? B(kind)[B(ma) >> 14] : B(slot) << 4 | B(part)) << 8 | B(ma) >> 8]++; rdold = rdn;
		if (V(unsupported)) unsup[V(w_val)]++;
		if (V(w_reg)) { unsigned n = V(w_num); if (n < 28) regs[n << 8 | V(w_val)]++; if (n == 46) curcmd = V(w_val); }
		if (V(fly_run) && V(dst_s)) clash++; if (V(spr_hit)) hits++;
		if ((V(wr) || V(rd)) && V(port) == 0 && V(cpu_req)) lostacc++;
		if (V(ce_flag) && !pce) { cmds++; cmdt0 = T; } if (!V(ce_flag) && pce) { cmdt += T - cmdt0; cmdtime[curcmd] += T - cmdt0; cmdn[curcmd]++; } pce = V(ce_flag);
		if (V(disp_now) && !V(mode_g4) && !V(mode_g1) && !V(mode_g7)) othermode++;
		if (ce) { T++; stuck = 0; } else if (++stuck > 100000) { fprintf(stderr, "stuck: T %lld frame %ld h %d v %d draw %d cpu_req %d command %d state %d\n", T, fr, V(h), V(v), V(dst_s), V(cpu_req), V(ce_flag), V(cst)); break; }
		// end of a picture, at the time MAME says or where it should be
		ll due = cmp && nf < mf.size() ? mf[nf] : FR0 + FRP * (ll)nf;
		if (ce && T - held >= due && !B(hold)) {
			long k = nf++;
			if (cmp && k < (long)mf.size()) {
				if (mr && fread(mram.data(), 1, 65536, mr) == 65536) {
					long b = 0, st = 0; for (int i = 0; i < 65536; i++) if (view(i) != mram[i] && !(sexy && (B(kind)[i >> 14] & 0x7d)))   /* MAME gives no defined memory for unknown kinds */ { if (sexy ? i >= 0x80 && i < 0x100 : i >= 0xff80 && i < 0xffff) { st++; continue; }   /* the stack: an interrupt a few cycles earlier or later */ if (b++ < 6) note("memory frame %ld %04x ours %02x MAME %02x\n", k, i, view(i), mram[i]); }
					b ? rambad++ : ramok++; if (st && !b) ramst++;
				}
				if (k % VR == 0 && mv && fread(mvr.data(), 1, 131072, mv) == 131072) {
					long b = 0; for (int i = 0; i < 131072; i++) if (vram(i) != mvr[i]) { if (b++ < 6) note("video memory frame %ld %05x ours %02x MAME %02x\n", k, i, vram(i), mvr[i]); }
					b ? vrbad++ : vrok++;
				}
				if (mp && fread(mimg.data(), 3, N, mp) == (size_t)N) {
					if (num("maz", 0) && want(k)) ppm(p + "_m" + std::to_string(k) + ".ppm", mimg);
					if (havelast) {
						long b = 0; int fx = -1, fy = -1; for (int i = 0; i < N; i++) if (last2[i] != mimg[i]) { b++; if (fx < 0) { fx = i % W; fy = i / W; } }
						long b2 = 0; for (int i = 0; i < N; i++) if (last[i] != mimg[i]) b2++; if (!b2) lagok++;
						picframes++; if (b) { picbad++; dotsbad += b; worst = std::max(worst, b); note("picture %ld: %ld dots differ, first x %d y %d ours %02x%02x%02x MAME %02x%02x%02x\n", k, b, fx, fy, last2[fy * W + fx].c[0], last2[fy * W + fx].c[1], last2[fy * W + fx].c[2], mimg[fy * W + fx].c[0], mimg[fy * W + fx].c[1], mimg[fy * W + fx].c[2]); } else picok++;
					}
				}
			}
			if (havelast && want(k)) ppm(p + "_" + std::to_string(k) + ".ppm", last);
			if (dumps.count(k)) for (int i = 0; i < 65536; i++) fputc(view(i), du);
			apply(k - 1);     // MAME gives an input to the program one picture later
			fr++;
			if (logs && fr % 300 == 0) { for (int i = 0; i < 131072; i++) mix(ram[i]), mix(vram(i)); char z[60]; snprintf(z, 60, " %ld:%016llx/%ld", fr, sum, ints); sums += z; }
			if (fr % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
		}
		tick(); clk++;
		int s = (short)t->audio; peak = std::max(peak, abs(s));
		if (au && (ce || !as) && (acc += 48000) >= CLK) { acc -= CLK; short z = s; fwrite(&z, 2, 1, au); }
		if (!t->ce_pix) continue;
		bool hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync;
		if (pos) {
			if ((hsy && !hb) || (vsy && !vbl)) over++;
			if (hsy && !phs) npulse++; if (!hsy && phs && T - hs0 != 100) narrow++; if (vsy && !pvs) vlines = 0; if (vsy && hsy && !phs) vlines++;
			if (vbl) posnew = true; if (!vbl && !hb && posnew) { posnew = false; if (poscount >= 0) { bool good = !over && npulse == 262 && !narrow && vlines == 3; good ? posok++ : posbad++; if (!good) note("position %ld: H %d V %d overlap %ld line pulses %ld narrow %ld picture pulse %ld lines\n", poscount, t->h_adj, t->v_adj, over, npulse, narrow, vlines); } over = npulse = narrow = 0; poscount++; if (poscount >= 0) { t->h_adj = poscount & 15; t->v_adj = poscount >> 4 & 15; put(); } }
		}
		if (hb && !phb) hbs = T; phb = hb;
		if (hsy && !phs) { hsp = T - hs0; hs0 = T; hf = T - hbs; } if (!hsy && phs) hsw = T - hs0;
		if (vsy && !pvs) { vsp = T - vs0; vs0 = T; } if (!vsy && pvs) vsw = T - vs0; phs = hsy; pvs = vsy;
		if (!hb && !vbl) { unsigned c = t->rgb; img.push_back({{(u8)(c >> 16), (u8)(c >> 8), (u8)c}}); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != (size_t)N) { if (fr > 1) badsize++; }
			else { if (t->flip) std::reverse(img.begin(), img.end()); last2 = last; last = img; havelast = true; }
			if (model && snap && havelast) {
				Snap s1; take(s1); std::vector<int> a, b; paint(s0, a); paint(s1, b); long bad = 0, n = 0; int f = -1;
				for (int i = 0; i < N; i++) if (a[i] == b[i] && a[i] >= 0) { n++; const Px &z = last[i]; if ((z.c[0] << 16 | z.c[1] << 8 | z.c[2]) != a[i]) { if (f < 0) f = i; bad++; } }
				modn += n; if (n > N / 2) { bad ? modb++ : moda++; modes[s0.r[25]]++; }
				if (bad) note("model %ld: %ld dots of %ld differ, first x %d y %d ours %02x%02x%02x model %06x  R2 %02x R7 %02x R23 %02x R25 %02x R26 %02x R27 %02x\n", fr, bad, n, f % W, f / W, last[f].c[0], last[f].c[1], last[f].c[2], a[f], s0.r[2], s0.r[7], s0.r[23], s0.r[25], s0.r[26], s0.r[27]);
			}
			if (poke >= 0 && fr >= poke) { auto rnd = [&] { seed = seed * 1103515245 + 12345; return seed >> 16; }; V(r)[25] = rnd() & 31; V(r)[26] = rnd() & 63; V(r)[27] = rnd() & 7; V(r)[23] = rnd(); V(r)[2] = 31 | (rnd() & 32); V(r)[7] = rnd(); V(r)[8] |= 2; }
			img.clear();
		}
		if (!vbl && pvb && model) { take(s0); snap = true; }
		pvb = vbl;
	}
	auto spread = [&](std::map<ll, long> &h) { ll n = 0; for (auto &x : h) n += x.second; if (!n) return std::string("none"); std::ostringstream s; s << h.begin()->first << " to " << h.rbegin()->first << " cycles"; ll in = 0; for (auto &x : h) if (std::llabs(x.first) <= 60) in += x.second; s << ", " << in << " of " << n << " within 60"; return s.str(); };
	const double C = 21477272.;
	fprintf(res, "pictures %ld, %.1f s, switches %02x, video chip as %s\n", fr, T / C, t->in_dsw, as ? "MAME" : "on the board");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", C / 1000. / hsp, hsw * 1e6 / C, hf * 1e6 / C, C / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	printf("clocks %lld for %lld\n", clk, T);
	fprintf(res, "sound peak %d of 32767, writes to the sound chip %ld; clocks with sprites touching %ld\n", peak, fmw, hits);
	fprintf(res, "commands %lld, busy %.1f %% of the time;", cmds, 100. * cmdt / T); for (auto &x : cmdtime) fprintf(res, " %02x: %lld, mean %.0f us;", x.first, cmdn[x.first], x.second * 1e6 / C / std::max(1LL, cmdn[x.first])); fprintf(res, "\n");
	fprintf(res, "commands not built: %zu kinds", unsup.size()); for (auto &x : unsup) fprintf(res, " %02x:%ld", x.first, x.second);
	fprintf(res, "; shown in another mode: %ld; sprites late: %ld; accesses too close: %ld\n", othermode, clash, lostacc);
	if (pos) fprintf(res, "positions with the whole sync clear of the picture: %ld, not: %ld\n", posok, posbad);
	if (logs) fprintf(res, "pauses %lld, %.1f s; program %.1f s, interrupts %ld; sums%s\n", holds, held / C, (T - held) / C, ints, sums.c_str());
	if (model) { fprintf(res, "pictures against the model: equal %ld, different %ld, %.1f million dots; register 25:", moda, modb, modn / 1e6); for (auto &x : modes) fprintf(res, " %02x: %ld", x.first, x.second); fprintf(res, "\n"); }
	if (cmp) {
		fprintf(res, "port writes %ld of %zu, in another order %ld, different %ld, time %s; status looked at %ld times, MAME %ld\n", wm, nmm, wmord, wmbad, spread(hm).c_str(), po.polls, pm.polls);
		fprintf(res, "memory at each picture: equal %ld (%ld of them but for bytes of the stack), different %ld; video memory: equal %ld, different %ld\n", ramok, ramst, rambad, vrok, vrbad);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots; equal to our picture after it %ld\n", picok, picframes, picbad, worst, dotsbad, lagok);
	}
	if (num("more", 0)) { fprintf(res, "open bus:"); for (auto &x : open_r) fprintf(res, " %02x:%02x:%ld", x.first >> 8, x.first & 255, x.second); fprintf(res, "\nregisters:"); for (auto &x : regs) if (x.second < 100000) fprintf(res, " R%d=%02x:%ld", x.first >> 8, x.first & 255, x.second); fprintf(res, "\n"); }
#ifdef STORE
	fprintf(res, "SDRAM: %d reads, wrong %d, longest %d clocks of 42.95 MHz, there at least %d clocks before the end\n", (int)r->top__DOT__reads, (int)r->top__DOT__wrong, (int)r->top__DOT__longest, (int)r->top__DOT__margin);
#endif
	if (wl) fclose(wl); if (du) fclose(du); fclose(res); fclose(dif); if (au) fclose(au); return 0;
}
