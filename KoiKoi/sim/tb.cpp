// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it, picture rate, interrupt and processor clock as in MAME
//   script=<file>   "frame name mask 0|1", the same file as for MAME: SYS is port 9000, K1_1 to K1_4 and K2_1 to K2_4 the key rows
//   dsw=<hex> sys=<hex, port 9000 at rest> turn=1 hadj= vadj= mark1= mark2= shot=<n,n,..|every:n> maz=1 also MAME's  wav=1 log=1 pauses=<seed> random pauses pgap=<longest time between them> hv=<n> positions changed at random moments bat=1 battery memory kept, rst=<n> reset at picture n as=<0|1> fast=<0|1>
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vkoikoi_board.h"
#include "Vkoikoi_board___024root.h"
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
#define B(x) r->koikoi_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
struct Ev { ll c; unsigned a, d; };
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0x6100); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = num("as", cmp);
	std::deque<Ev> mm; long mf = 0; FILE *mp = 0, *mr = 0;
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { char t; ll c; unsigned a, d; if (sscanf(s.c_str(), "%c %lld %x %x", &t, &c, &a, &d) != 4) continue; if (t == 'm') mm.push_back({c, a, d}); else mf++; }
		if (num("pix", 1)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r");
	}
	size_t nmm = mm.size();
	struct S { std::string p; unsigned k; int v; }; std::multimap<long, S> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); if (!s) return 2; std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> v) sc.insert({fr, {n, k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto *t = new Vkoikoi_board; auto *r = t->rootp;
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	bool turn = num("turn", 0); u8 idle = num("sys", 0xBF, 16), sys = 0, key[8]; for (auto &k : key) k = 0x1f;
	t->as_mame = as; t->cpu_fast = num("fast", 0); t->turn = turn; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause_in = 0; ll pseed = num("pauses", 0), pnext = pseed ? 3000000 : -1, npause = 0, ptime = 0; const ll pgap = num("pgap", 30000000); ll hvn = num("hv", 0), hvnext = hvn ? 1500000 + rand() % 500000 : -1, hvdone = 0, hvin = 0; std::map<ll, long> wh, wv; std::set<int> hvs; srand(pseed + num("seed", 0)); t->reset = 1; t->battery = num("bat", 0); t->nv_wr = 0; t->nv_addr = 0; long rst = num("rst", -1);
	t->mark1 = num("mark1", 0); t->mark2 = num("mark2", 0); t->in_dsw = num("dsw", 5, 16); t->in_sys = idle; t->in_key = 0x1f;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 2100; i++) tick();
	// MAME starts at the end of a picture; lead: clocks the processor gets before it
	// MAME's Z80 starts with FFFF in IX and IY, seen when the program pushes them (order of the registers: 0 first)
	if (as) { r->koikoi_board__DOT__cpu__DOT__u0__DOT__regs__DOT__n7859_q = 0x000000ff000000ffull; r->koikoi_board__DOT__cpu__DOT__u0__DOT__regs__DOT__n7860_q = 0x000000ff000000ffull; }
	t->reset = 0; B(cacc) = num("c0", 0); B(half) = 0; for (int i = num("lead", 0); i > 0; i--) tick();
	B(timing__DOT__h) = num("h0", 0); B(timing__DOT__v) = 240; B(extra) = 0; B(pdiv) = 0; B(adiv) = 0;
	auto &wram = B(ram__DOT__mem); auto &cr = B(code_ram__DOT__mem); auto &ar = B(attr_ram__DOT__mem);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0, *lg = num("log", 0) ? fopen((p + ".log").c_str(), "w") : 0;
	long ndif = 0; auto note = [&](const char *fmt, auto... a) { if (ndif++ < 400) fprintf(dif, fmt, a...); };
	ll clk = 0, cyc = 0, acc = 0; const ll CLK = as ? 15468000 : 15468480;
	long wm = 0, wmbad = 0; std::map<ll, long> hm;
	long fr = 0, ramok = 0, rambad = 0, stk = 0, picok = 0, picbad = 0, worst = 0, badsize = 0, picframes = 0; ll dotsbad = 0, unexp = 0;
	long vb = 0, vblost = 0, cnt[2] = {0, 0}; u8 pcnt = 0; ll nmi0 = 0, hmax = 0, htot = 0, hn = 0; int peak = 0, low = 0; long outside = 0;
	const int N = 57344, RN = 4096;
	std::vector<unsigned> img, prevm, curm(N); std::vector<u8> mraw(65536 * 4), mram(RN); std::vector<unsigned> shown;
	std::map<unsigned, long> outs;
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; if (s.p == "SYS") sys = s.v ? sys | s.k : sys & ~s.k; else { int n = (s.p[1] - '1') * 4 + s.p[3] - '1'; key[n & 7] = s.v ? key[n & 7] & ~s.k : key[n & 7] | s.k; } } t->in_sys = idle ^ sys; };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { unsigned c = m[x * 256 + 255 - y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0, hmn = 1e9, hmx = 0, vmn = 1e9, vmx = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0, nvs = 0;
	bool started = false, pend = false;
	std::ofstream ram; if (num("ram", 0)) ram.open(p + ".ram", std::ios::binary);
	while (fr < frames) {
		if (B(cen_p)) cyc++;
		bool ow = B(mwr) && (B(ma) >> 12) == 9;
		if (B(iow) || ow) {
			unsigned a = ow ? 0x90 | (B(ma) & 7) : B(ma) & 7, d = B(mdo); ll c = cyc;
			if (a == 0x97) { if (!(d & 1)) { if (!nmi0) nmi0 = c; } else if (nmi0) { ll n = c - nmi0; nmi0 = 0; hmax = std::max(hmax, n); htot += n; hn++; } }
			else if (ow) outs[a << 8 | d]++;
			if (a != 2) {
				if (lg && a != 0x97) fprintf(lg, "%ld %lld %x %02x\n", fr, cyc, a, d);
				if (cmp) { if (mm.empty()) note("write %x %02x not in MAME\n", a, d); else { Ev e = mm.front(); mm.pop_front(); if (e.a != a || e.d != d) { wmbad++; note("write %ld frame %ld ours %lld %x %02x MAME %lld %x %02x\n", wm, fr, c, a, d, e.c, e.a, e.d); } else hm[c - e.c]++; } }
				wm++;
			}
		}
		u8 co = t->counter; for (int i = 0; i < 2; i++) if ((co & ~pcnt) >> i & 1) cnt[i]++; pcnt = co;
		bool pe = B(picture_end); if (pe) { vb++; if (!(B(latch) >> 7)) vblost++; }
		if (!started || pe) {
			if (started) {
				long k = fr;   // number of MAME's call
				if (cmp && k < mf) {
					if (mr && fread(mram.data(), 1, RN, mr) == (size_t)RN) {
						long b = 0, st = 0;
						for (int i = 0; i < RN; i++) { u8 q = i < 2048 ? wram[i] : i < 3072 ? cr[i & 1023] : ar[i & 1023]; if (q != mram[i]) { bool sk = i >= 0x300 && i < 0x3D0; sk ? st++ : b++; if (!sk) note("memory frame %ld %04x ours %02x MAME %02x\n", k, i < 2048 ? 0x6000 + i : 0x7000 + i - 2048, q, mram[i]); } }
						b ? rambad++ : ramok++; if (st) stk++;
					}
					if (mp && fread(mraw.data(), 1, 65536 * 4, mp) == (size_t)65536 * 4) {
						std::vector<unsigned> m(N); auto px = [&](int i) { return (unsigned)(mraw[i*4] | mraw[i*4+1] << 8 | mraw[i*4+2] << 16); };
						for (int i = 0; i < N; i++) m[i] = px(i + 4096);
						for (int i = 0; i < 4096; i++) if (px(i) != px(0) || px(i + 61440) != px(0)) { outside++; break; }
						if (num("maz", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", m);
						prevm.swap(curm); curm.swap(m); pend = true;
					}
				}
				if (ram.is_open()) { ram.write((char *)&wram[0], 2048); ram.write((char *)&cr[0], 1024); ram.write((char *)&ar[0], 1024); }
			}
			apply(started ? fr : -1);
		}
		if (B(cen_p)) { u8 k = 0x1f, w = t->key_row; for (int i = 0; i < 8; i++) if (!(w >> i & 1)) k &= key[i]; t->in_key = k; }
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; unsigned dot = t->rgb; tick(); clk++;
		if (pseed && clk == pnext) { t->pause_in = !t->pause_in; npause += t->pause_in; ll q = t->pause_in ? 1000 + rand() % 12000000 : 1000 + rand() % pgap; if (t->pause_in) ptime += q; pnext = clk + q; }
		if (hvn && clk == hvnext) { int h = rand() & 15, v = rand() & 15; if (rand() & 1) t->h_adj = h; if (rand() & 1) t->v_adj = v; hvs.insert(t->h_adj); hvs.insert(t->v_adj + 16); hvdone++; if (t->hsync || t->vsync) hvin++; hvnext = hvdone < hvn ? clk + 1 + (rand() % 3 ? rand() % 600000 : rand() % 3000) : -1; }
		if (ce) { int m = (short)t->audio; peak = std::max(peak, m); low = std::min(low, m); }
		if (au && (acc += 48000) >= CLK) { acc -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		started = true;
		if (pe) fr++;
		if (pe && fr == rst) t->reset = 1; if (pe && fr == rst + 3) t->reset = 0;
		if (!ce) continue;
		if (hb && !phb) hbs = clk; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; if (fr > 2) { hmn = std::min(hmn, hsp); hmx = std::max(hmx, hsp); } } if (!hsy && phs) { hsw = clk - hs0; wh[hsw]++; }
		if (vsy && !pvs) { vsp = clk - vs0; vs0 = clk; nvs++; if (fr > 2) { vmn = std::min(vmn, vsp); vmx = std::max(vmx, vsp); } } if (!vsy && pvs) { vsw = clk - vs0; wv[vsw]++; } phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(dot); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != (size_t)N) { if (fr > 1) badsize++; }
			else {
				if (turn && !num("noturn", 0)) std::reverse(img.begin(), img.end());
				long k = fr - 1;
				if (shots.count(k) || (every && k % every == 0)) ppm(p + "_" + std::to_string(k) + ".ppm", img);
				// MAME hands out at call k the picture it made one before
				if (cmp && pend && shown.size() == (size_t)N) {
					long b = 0, u = 0; int fx = -1, fy = -1; for (int i = 0; i < N; i++) if (shown[i] != curm[i]) { b++; if (fx < 0) { fx = i & 255; fy = i >> 8; } if (prevm.size() != (size_t)N || shown[i] != prevm[i]) u++; }
					picframes++; if (b) { picbad++; dotsbad += b; unexp += u; worst = std::max(worst, b); note("picture %ld: %ld dots differ, %ld also from the one before, first x %d y %d\n", k, b, u, fx, fy + 16); } else picok++;
					pend = false;
				}
				shown = img;
			}
			img.clear();
			if (fr % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
		}
		pvb = vbl;
	}
	auto spread = [&](std::map<ll, long> &h) { ll n = 0; for (auto &x : h) n += x.second; if (!n) return std::string("none"); std::ostringstream s; s << h.begin()->first << " to " << h.rbegin()->first << " cycles"; ll in = 0; for (auto &x : h) if (std::abs(x.first) <= 40) in += x.second; s << ", " << in << " of " << n << " within 40"; return s.str(); };
	fprintf(res, "pictures %ld, %.1f s, switches %02x, timing %s\n", fr, clk / (double)CLK, (unsigned)t->in_dsw, as ? "MAME" : "board");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "all lines %lld to %lld clocks, all pictures %lld to %lld clocks, %ld vertical syncs\n", hmn, hmx, vmn, vmx, nvs);
	fprintf(res, "interrupts %ld (missed %ld), closed for mean %lld longest %lld cycles; sound %d to %d of 32767; coin counter %ld, paid out %ld\n", vb, vblost, hn ? htot / hn : 0, hmax, low, peak, cnt[1], cnt[0]);
	if (cmp) {
		std::vector<std::pair<long, ll>> q; for (auto &x : hm) q.push_back({x.second, x.first}); std::sort(q.rbegin(), q.rend()); fprintf(res, "cycles later than MAME:"); for (size_t i = 0; i < q.size() && i < 14; i++) fprintf(res, " %lld:%ld", q[i].second, q[i].first); fprintf(res, "\n");
		fprintf(res, "port writes %ld of %zu, different %ld, time %s\n", wm, nmm, wmbad, spread(hm).c_str());
		fprintf(res, "memory at each picture: equal %ld, different %ld (stack different %ld)\n", ramok, rambad, stk);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots, of these unlike the picture before too %lld; MAME's rows outside our picture not empty in %ld\n", picok, picframes, picbad, worst, dotsbad, unexp, outside);
	}
	if (pseed) fprintf(res, "pauses %lld, asked for %.1f s in all\n", npause, ptime / (double)CLK);
	if (hvn) { fprintf(res, "H and V Position changed %lld times, %lld of them during a sync pulse, %zu of 32 values used\nwidth of the line syncs in clocks:", hvdone, hvin, hvs.size()); for (auto &x : wh) fprintf(res, " %lld:%ld", x.first, x.second); fprintf(res, "\nwidth of the picture syncs in clocks:"); for (auto &x : wv) fprintf(res, " %lld:%ld", x.first, x.second); fprintf(res, "\n"); }
	fprintf(res, "outputs:"); for (auto &x : outs) fprintf(res, " %x:%ld", x.first, x.second); fprintf(res, "\n");
	fclose(res); fclose(dif); if (au) fclose(au); if (lg) fclose(lg); return 0;
}
