// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it, frame as in MAME
//   script=<file>   "frame port mask 0|1", the same file as for MAME
//   dsw=<hex, two switches> turn=1 hadj= vadj= mark1= mark2=  shot=<n,n,..|every:n>  maz=1 also MAME's  wav=1  as=<0|1> timing of MAME  events=1 restarts, interrupts, writes and credits with their cycle to <prefix>.ev  ramout=1 work memory at each picture to <prefix>.ram
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vjantotsu_board.h"
#include "Vjantotsu_board___024root.h"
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
#define B(x) r->jantotsu_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
struct Ev { ll c; unsigned a, d; };
static unsigned rgb(u8 p) {
	int R = (p & 1) * 0x21 + (p >> 1 & 1) * 0x47 + (p >> 2 & 1) * 0x97, G = (p >> 3 & 1) * 0x21 + (p >> 4 & 1) * 0x47 + (p >> 5 & 1) * 0x97, L = (p >> 6 & 1) * 0x47 + (p >> 7) * 0x97;
	return R << 16 | G << 8 | L;
}
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0x14020); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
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
	auto *t = new Vjantotsu_board; auto *r = t->rootp;
	const bool nocpu = num("nocpu", 0);
	auto tick = [&]() { bool c = t->cpu_step && !nocpu; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	bool turn = num("turn", 0); unsigned dsw = num("dsw", 0x1047, 16);
	t->as_mame = as; t->mame_late = num("late", 1); t->turn = turn; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->reset = 1;
	t->mark1 = num("mark1", 15); t->mark2 = num("mark2", 15);
	t->in_dsw1 = dsw >> 8; t->in_dsw2 = dsw & 255; u8 coin = 3, key[8]; for (auto &k : key) k = 0x3f; t->in_coin = 3; t->in_key = 0x3f;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 8200; i++) tick();
	// MAME starts at the end of a picture. Two dots further, every port write is at the same cycle as in MAME
	B(timing__DOT__h) = num("h0", 2); B(timing__DOT__v) = 240; B(timing__DOT__extra) = 0; B(pdiv) = 0; B(cacc) = 0; B(half) = 0; t->reset = 0;
	auto &wram = B(ram__DOT__mem);
	const u8 *vr[4] = {&B(planes__BRA__0__KET____DOT__vram__DOT__mem)[0], &B(planes__BRA__1__KET____DOT__vram__DOT__mem)[0], &B(planes__BRA__2__KET____DOT__vram__DOT__mem)[0], &B(planes__BRA__3__KET____DOT__vram__DOT__mem)[0]};
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0, *ro = num("ramout", 0) ? fopen((p + ".ram").c_str(), "wb") : 0, *ev = num("events", 0) ? fopen((p + ".ev").c_str(), "w") : 0, *lg = num("log", 0) ? fopen((p + ".log").c_str(), "w") : 0;
	long ndif = 0; auto note = [&](const char *fmt, auto... a) { if (ndif++ < 400) fprintf(dif, fmt, a...); };
	ll clk = 0, cyc = 0, acc = 0; const ll CLK = 18432000;
	long wm = 0, wmbad = 0; std::map<ll, long> hm;
	long fr = 0, ramok = 0, rambad = 0, stk = 0, picok = 0, picbad = 0, worst = 0, badsize = 0, picframes = 0, picoff = 0; ll dotsbad = 0, unexp = 0;
	long vb = 0, vblost = 0; ll nmi0 = 0, hmax = 0, htot = 0, hn = 0; int peak = 0, low = 0; unsigned pk1 = 0; int vk = 0;
	const int N = 57344; int RN = 2048 + 32768;
	std::vector<unsigned> img, prevm, curm(N); std::vector<u8> mraw(N * 4), mram(2048 + 32768); std::vector<unsigned> shown; bool off = false, offp = false;
	std::map<unsigned, long> modes, talks, rows;
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; if (s.p == "COINS") { u8 m = s.k >> 6; coin = s.v ? coin & ~m : coin | m; } else { int n = (s.p[2] - '1') * 4 + s.p[4] - '1'; key[n & 7] = s.v ? key[n & 7] & ~s.k : key[n & 7] | s.k; } } };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { unsigned c = m[x * 256 + 255 - y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0;
	bool started = false, pend = false;
	bool fo = false, ino = false; unsigned cr = 0; int run = 0; long starts = 0, taken = 0, lostn = 0;
	while (fr < frames) {
		if (B(cen_p)) cyc++;
		if (B(iow)) {
			unsigned a = B(ma) & 7, d = B(mdo); ll c = cyc;
			if (a == 7) { modes[d & 0x3f]++; if (!(d & 1)) { if (!nmi0) nmi0 = c; } else if (nmi0) { ll n = c - nmi0; nmi0 = 0; hmax = std::max(hmax, n); htot += n; hn++; } }
			if (a == 2) talks[d]++;
			if (a == 4) rows[d]++;
			if (lg && a != 7 && a != 4) fprintf(lg, "%ld %x %02x\n", fr, a, d);
			if (cmp) { if (mm.empty()) note("write %x %02x not in MAME\n", a, d); else { Ev e = mm.front(); mm.pop_front(); if (e.a != a || e.d != d) { wmbad++; note("write %ld frame %ld ours %lld %x %02x MAME %lld %x %02x\n", wm, fr, c, a, d, e.c, e.a, e.d); } else hm[c - e.c]++; } }
			wm++;
		}
		{ bool fe = !B(m1_n) && !B(mreq_n);
			if (fe && !fo) { unsigned a = B(ma); if (a == 0) { starts++; if (ev) fprintf(ev, "R %lld\n", cyc); } if (a == 0x66) { taken++; ino = false; if (ev) fprintf(ev, "N %lld\n", cyc); } } fo = fe; }
		if (ev) { if (B(iow) && (B(ma) & 7) < 4) fprintf(ev, "m %lld %x %02x\n", cyc, B(ma) & 7, B(mdo));
			if (wram[6] != cr) { cr = wram[6]; fprintf(ev, "C %lld %u\n", cyc, cr); } if (wram[1] >> 7 != run) { run = wram[1] >> 7; fprintf(ev, "G %lld %d\n", cyc, run); } }
		if (B(picture_end)) { if (!B(nmi_on) || ino) { lostn++; if (ev) fprintf(ev, "L %lld %d\n", cyc, (int)B(nmi_on)); } if (B(nmi_on)) ino = true; }
		bool pe = B(picture_end); if (pe) { vb++; if (!B(nmi_on)) vblost++; }
		if (!started || pe) {
			if (started) {
				long k = fr;   // number of MAME's call
				if (ro) for (int i = 0; i < 2048; i++) fputc(wram[i], ro);
				if (cmp && k < mf) {
					RN = 2048 + (k % 16 ? 0 : 32768);     // the picture memory in every 16th
					if (mr && fread(mram.data(), 1, RN, mr) == (size_t)RN) {
						long b = 0, st = 0;
						for (int i = 0; i < RN; i++) { u8 q = i < 2048 ? wram[i] : vr[(i - 2048) >> 13][(i - 2048) & 8191]; if (q != mram[i]) { bool sk = i >= 0x680 && i < 0x7D0; sk ? st++ : b++; if (!sk) note("memory frame %ld %05x ours %02x MAME %02x\n", k, i, q, mram[i]); } }
						b ? rambad++ : ramok++; if (st) stk++;
					}
					if (mp && fread(mraw.data(), 1, N * 4, mp) == (size_t)N * 4) {
						std::vector<unsigned> m(N); for (int i = 0; i < N; i++) m[i] = mraw[i*4] | mraw[i*4+1] << 8 | mraw[i*4+2] << 16;
						if (num("maz", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", m);
						prevm.swap(curm); curm.swap(m); pend = true;
					}
				}
			}
			apply(started ? fr - 1 : -2);     // MAME gives an input to the program one picture later
		}
		if (B(cen_p)) { u8 k = 0x3f, w = t->key_row; for (int i = 0; i < 8; i++) if (!(w >> i & 1)) k &= key[i]; t->in_key = k; t->in_coin = coin; }
		if (!B(show)) off = true;
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; u8 dot = t->prom_q; tick(); clk++;
		if (ce) { int m = (int)(B(mix) << 14) >> 14; peak = std::max(peak, m); low = std::min(low, m); pk1 = std::max<unsigned>(pk1, B(psg1) + B(psg2)); int v = (int)(B(voice) << 20) >> 20; vk = std::max(vk, std::abs(v)); }
		if (au && (acc += 48000) >= CLK) { acc -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		started = true;
		if (pe) fr++;
		if (!ce) continue;
		if (hb && !phb) hbs = clk; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; } if (!hsy && phs) hsw = clk - hs0;
		if (vsy && !pvs) { vsp = clk - vs0; vs0 = clk; } if (!vsy && pvs) vsw = clk - vs0; phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(rgb(dot)); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != (size_t)N) { if (fr > 1) badsize++; }
			else {
				if (turn) std::reverse(img.begin(), img.end());
				long k = fr - 1;
				if (shots.count(k) || (every && k % every == 0)) ppm(p + "_" + std::to_string(k) + ".ppm", img);
				// MAME hands out at call k the picture it made one before
				if (cmp && pend && shown.size() == (size_t)N) {
					long b = 0, u = 0; int fx = -1, fy = -1; for (int i = 0; i < N; i++) if (shown[i] != curm[i]) { b++; if (fx < 0) { fx = i & 255; fy = i >> 8; } if (prevm.size() != (size_t)N || shown[i] != prevm[i]) u++; }
					if (offp) picoff++; else { picframes++; if (b) { picbad++; dotsbad += b; unexp += u; worst = std::max(worst, b); note("picture %ld: %ld dots differ, %ld also from the one before, first x %d y %d\n", k, b, u, fx, fy + 16); } else picok++; }
					pend = false;
				}
				shown = img;
			}
			offp = off; off = false; img.clear();
			if (fr % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
		}
		pvb = vbl;
	}
	auto spread = [&](std::map<ll, long> &h) { ll n = 0; for (auto &x : h) n += x.second; if (!n) return std::string("none"); std::ostringstream s; s << h.begin()->first << " to " << h.rbegin()->first << " cycles"; ll in = 0; for (auto &x : h) if (std::abs(x.first) <= 40) in += x.second; s << ", " << in << " of " << n << " within 40"; return s.str(); };
	fprintf(res, "pictures %ld, %.1f s, switches %04x, timing %s\n", fr, clk / (double)CLK, dsw, as ? "MAME" : "board");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "interrupts %ld (missed %ld), closed for mean %lld longest %lld cycles; sound %d to %d of 32767 (both sound chips %u, speech %d of 2047)\n", vb, vblost, hn ? htot / hn : 0, hmax, low, peak, pk1, vk);
	fprintf(res, "program starts %ld, interrupts taken %ld, lost %ld\n", starts, taken, lostn);
	if (cmp) {
		std::vector<std::pair<long, ll>> q; for (auto &x : hm) q.push_back({x.second, x.first}); std::sort(q.rbegin(), q.rend()); fprintf(res, "cycles later than MAME:"); for (size_t i = 0; i < q.size() && i < 14; i++) fprintf(res, " %lld:%ld", q[i].second, q[i].first); fprintf(res, "\n");
		fprintf(res, "port writes %ld of %zu, different %ld, time %s\n", wm, nmm, wmbad, spread(hm).c_str());
		fprintf(res, "memory at each picture: equal %ld, different %ld (stack different %ld)\n", ramok, rambad, stk);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots, of these unlike the picture before too %lld; %ld more with the picture off\n", picok, picframes, picbad, worst, dotsbad, unexp, picoff);
	}
	fprintf(res, "port 7 without the plane:"); for (auto &x : modes) fprintf(res, " %02x:%ld", x.first, x.second);
	fprintf(res, "\nrows:"); for (auto &x : rows) fprintf(res, " %02x:%ld", x.first, x.second);
	fprintf(res, "\nspeech:"); for (auto &x : talks) fprintf(res, " %02x:%ld", x.first, x.second); fprintf(res, "\n");
	fclose(res); fclose(dif); if (au) fclose(au); if (ro) fclose(ro); if (ev) fclose(ev); if (lg) fclose(lg); return 0;
}
