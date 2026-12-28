// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it, interrupts at MAME's times
//   script=<file>   "picture name 0|1", the same file as for MAME: P1_n and P2_n key number n of a panel, C1 and C2 coins
//   dsw=<hex> turn=1 hadj= vadj= mark1= mark2= shot=<n,n,..|every:n> maz=1 also MAME's  wav=1 log=1 pauses=<seed> random pauses  moves=<seed> positions changed at random times  rst=<n> reset at picture n
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vdaifugo_board.h"
#include "Vdaifugo_board___024root.h"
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
#define B(x) r->daifugo_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
struct Ev { ll c; unsigned a, d; };
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	const size_t RS = 0xD120; std::vector<u8> rom(RS); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, RS, f) != RS) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame");
	std::deque<Ev> mm; std::deque<ll> mi, mfr; FILE *mp = 0, *mr = 0;
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { char t, q[8]; ll c; unsigned d; if (sscanf(s.c_str(), "%c %lld %7s %x", &t, &c, q, &d) != 4) continue; if (t == 'm') mm.push_back({c, *q == 'r' ? 0x9000 : (unsigned)strtoul(q, 0, 16), d}); else if (t == 'I') mi.push_back(c); else mfr.push_back(c); }
		if (num("pix", 1)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r");
	}
	size_t nmm = mm.size(), nmi = mi.size(); long mf = mfr.size();
	std::multimap<long, std::pair<std::string, int>> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); if (!s) return 2; std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; int v; if (q >> fr >> n >> v) sc.insert({fr, {n, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto *t = new Vdaifugo_board; auto *r = t->rootp;
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	bool turn = num("turn", 0); long rst = num("rst", -9);
	t->as_mame = cmp; t->sim_irq = 0; t->turn = turn; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause_in = 0; ll pseed = num("pauses", 0), pnext = pseed ? 1500000 : -1, npause = 0, ptime = 0; srand(pseed); t->reset = 1;
	t->mark1 = num("mark1", 0); t->mark2 = num("mark2", 0); t->in_dsw = num("dsw", 0xf8, 16); t->keys1 = t->keys2 = 0; t->coin = 0;
	for (size_t i = 0; i < RS; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 2100; i++) tick();
	t->reset = 0; B(cacc) = 0; B(half) = 0;
	auto &wram = B(ram__DOT__mem); auto &cr = B(code_ram__DOT__mem); auto &ar = B(attr_ram__DOT__mem);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0, *lg = num("log", 0) ? fopen((p + ".log").c_str(), "w") : 0;
	std::map<char, long> ndif; auto note = [&](const char *fmt, auto... a) { if (ndif[*fmt]++ < 150) fprintf(dif, fmt, a...); };
	const ll CLK = 12000000; const int LEAD = num("lead", 26);
	ll clk = 0, cyc = 0, acc = 0, off = 0; bool have = false; long wm = 0, wmbad = 0; std::map<ll, long> hm, him;
	long fr = 0, ramok = 0, rambad = 0, picok = 0, picbad = 0, worst = 0, badsize = 0, picframes = 0; ll dotsbad = 0, unexp = 0, lateu = 0; long late = 0, latebad = 0;
	long vb = 0, acks = 0, lost = 0, bites = 0, cnt[2] = {0, 0}, cred = 0; u8 pcnt = 0; bool pack = false; int peak = 0, low = 0;
	const int W = 272, H = 224, N = W * H, RN = 4096;
	std::vector<unsigned> img, prevm, curm(N); std::vector<u8> mraw(N * 4), mram(RN); std::vector<unsigned> shown; std::map<unsigned, long> outs;
	int jpos = 0; bool jseen = false;   // JR and JA in a script: a step to the right and the button, as controls.sv does it for player 1
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &n = i->second.first; int v = i->second.second; if (n == "JR") { if (v) { auto c = t->cards1; if (jseen) { for (int i = 1; i < 8; i++) if (c >> ((jpos + i) & 7) & 1) { jpos = (jpos + i) & 7; break; } } jseen = true; } }
		else if (n == "JA") { static const int key[8] = {1, 2, 3, 4, 7, 9, 10, 8}; auto c = t->cards1; if (!(c >> jpos & 1)) for (int i = 1; i < 8; i++) if (c >> ((jpos - i) & 7) & 1) { jpos = (jpos - i) & 7; break; } if (!v) t->keys1 = 0; else if (jseen && (c >> jpos & 1)) t->keys1 = 1 << (key[jpos] - 1); }
		else if (n[0] == 'C') { int b = n[1] - '0'; t->coin = v ? t->coin | b : t->coin & ~b; } else { int b = atoi(n.c_str() + 3) - 1; auto &q = n[1] == '1' ? t->keys1 : t->keys2; q = v ? q | 1 << b : q & ~(1 << b); } } };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n%d %d\n255\n", H, W); for (int y = 0; y < W; y++) for (int x = 0; x < H; x++) { unsigned c = m[(H - 1 - x) * W + y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0, hmn = 1e9, hmx = 0, vmn = 1e9, vmx = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0, nvs = 0;
	std::map<unsigned, long> cards; bool pend = false;
	std::ofstream ram; if (num("ram", 0)) ram.open(p + ".ram", std::ios::binary);
	auto snap = [&]() {      // the end of a picture: number fr, as MAME calls it
		long k = fr;
		if (cmp && k < mf) {
			if (mr && fread(mram.data(), 1, RN, mr) == (size_t)RN) {
				long b = 0; for (int i = 0; i < RN; i++) { u8 q = i < 2048 ? wram[i] : i < 3072 ? cr[i & 1023] : ar[i & 1023]; if (q != mram[i]) { b++; note("memory frame %ld %04x ours %02x MAME %02x\n", k, i < 2048 ? 0x8800 + i : i < 3072 ? 0xa000 + i - 2048 : 0xb000 + i - 3072, q, mram[i]); } }
				b ? rambad++ : ramok++;
			}
			if (mp && k > 5 && fread(mraw.data(), 1, N * 4, mp) == (size_t)N * 4) {
				std::vector<unsigned> m(N); for (int i = 0; i < N; i++) m[i] = mraw[i*4] | mraw[i*4+1] << 8 | mraw[i*4+2] << 16;
				if (num("maz", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", m);
				prevm.swap(curm); curm.swap(m); pend = true;
			}
		}
		if (ram.is_open()) { ram.write((char *)&wram[0], 2048); ram.write((char *)&cr[0], 1024); ram.write((char *)&ar[0], 1024); }
		apply(k); cards[t->cards1 << 8 | t->cards2]++;
	};
	// MAME's Z80 starts with FFFF in IX and IY and 0 in AF', the T80 the other way round; seen when the program pushes them
	ll mseed = num("moves", 0), mnext = mseed ? 1500000 : -1, nmove = 0; std::map<ll, long> hw, vw, vln, gap; std::map<std::string, long> ppt; ll hbe = 0, mingap = 1e9, mintail = 1e9; bool opause = false; long nl = 0; if (mseed) srand(mseed);
	if (cmp) { for (int i = 0; i < 40; i++) tick(); r->daifugo_board__DOT__cpu__DOT__u0__DOT__regs__DOT__n7859_q = 0x000000ff000000ffull; r->daifugo_board__DOT__cpu__DOT__u0__DOT__regs__DOT__n7860_q = 0x000000ff000000ffull; r->daifugo_board__DOT__cpu__DOT__u0__DOT__n2038_q = 0; r->daifugo_board__DOT__cpu__DOT__u0__DOT__n2039_q = 0; }
	while (fr < frames) {
		if (B(cen_p)) {
			cyc++;
			if (cmp && have) {
				while (!mi.empty() && cyc >= mi.front() + off - LEAD) { if (t->sim_irq) lost++; t->sim_irq = 1; mi.pop_front(); }
				if (!mfr.empty() && cyc >= mfr.front() + off) { mfr.pop_front(); if (fr == 4) { B(timing__DOT__h) = 0; B(timing__DOT__v) = 224; B(pdiv) = 0; } snap(); fr++; }
			} else if (cmp && !mfr.empty() && cyc > mfr.front() + 200) { mfr.pop_front(); snap(); fr++; }
		}
		if (B(ack) && !pack) { acks++; t->sim_irq = 0; } pack = B(ack);
		bool ow = B(mwr) && (B(ma) >> 1) == 0x4000; bool rd = false;
		static bool pr = false; { bool q = B(ma) == 0x8000 && !r->daifugo_board__DOT__mreq_n && !r->daifugo_board__DOT__rd_n; if (!q && pr) rd = true; pr = q; }
		if (B(iow) || ow || rd) {
			unsigned a = rd ? 0x9000 : ow ? B(ma) : B(ma) & 255, d = rd ? r->daifugo_board__DOT__mcu_q : B(mdo);
			if (a == 0x60 || (a == 0x41 && 0)) outs[a << 8 | d]++;
			if (rd && (d & 0x80)) cred++;
			if (a != 0x24) {
				if (lg) fprintf(lg, "%ld %lld %x %02x\n", fr, cyc, a, d);
				if (cmp) { if (mm.empty()) note("write %x %02x not in MAME\n", a, d); else { Ev e = mm.front(); mm.pop_front(); if (!have) { have = true; off = cyc - e.c; } if (e.a != a || e.d != d) { wmbad++; note("write %ld frame %ld ours %lld %x %02x MAME %lld %x %02x\n", wm, fr, cyc - off, a, d, e.c, e.a, e.d); } else if (!rd) hm[cyc - e.c - off]++; } }
				wm++;
			}
		}
		if (B(bite)) bites++;
		u8 co = t->counter; for (int i = 0; i < 2; i++) if ((co & ~pcnt) >> i & 1) cnt[i]++; pcnt = co;
		bool pe = B(picture_end); if (pe && !cmp) { vb++; if (B(irq)) lost++; snap(); }
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; unsigned dot = t->rgb; tick(); clk++;
		if (pseed && clk == pnext) { t->pause_in = !t->pause_in; npause += t->pause_in; ll q = t->pause_in ? 1000 + rand() % 6000000 : 1000 + rand() % 15000000; if (t->pause_in) ptime += q; pnext = clk + q; }
		if (mseed && clk == mnext) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; nmove++; mnext = clk + 1 + rand() % 250000; }
		if (B(pause) != opause) { opause = !opause; ppt[std::string(opause ? "on" : "off") + " at line " + std::to_string(B(timing__DOT__v)) + " dot " + std::to_string(B(timing__DOT__h))]++; }
		if (ce) { int m = (short)t->audio; peak = std::max(peak, m); low = std::min(low, m); }
		if (au && (acc += 48000) >= CLK) { acc -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		if (pe && !cmp) fr++;
		if (pe && fr == rst) t->reset = 1; if (pe && fr == rst + 3) t->reset = 0;
		if (!ce) continue;
		if (hb && !phb) hbs = clk; if (!hb && phb && fr > 6) mintail = std::min(mintail, clk - hs0 - hsw); phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; if (fr > 5) { hmn = std::min(hmn, hsp); hmx = std::max(hmx, hsp); } } if (hsy && !phs) { nl++; if (fr > 6) mingap = std::min(mingap, hf); } if (!hsy && phs) { hsw = clk - hs0; if (fr > 6) hw[hsw]++; }
		if (vsy && !pvs) { vsp = clk - vs0; vs0 = clk; nvs++; if (fr > 6) { vmn = std::min(vmn, vsp); vmx = std::max(vmx, vsp); } } if (vsy && !pvs) { if (fr > 7) vln[nl]++; nl = 0; } if (!vsy && pvs) { vsw = clk - vs0; if (fr > 6) vw[vsw]++; } phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(dot); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != (size_t)N) { if (fr > 6) badsize++; }
			else {
				if (turn && !num("noturn", 0)) std::reverse(img.begin(), img.end());
				long k = fr - 1;
				if (shots.count(k) || (every && k % every == 0)) ppm(p + "_" + std::to_string(k) + ".ppm", img);
				// MAME hands out at call k the picture it made one before
				if (cmp && pend && fr > 8 && shown.size() == (size_t)N) {
					long b = 0, u = 0; int fx = -1, fy = -1; for (int i = 0; i < N; i++) if (shown[i] != curm[i]) { b++; if (fx < 0) { fx = i % W; fy = i / W; } if (shown[i] != prevm[i]) u++; }
					if (k >= 260) { late++; if (b) latebad++; lateu += u; }
					picframes++; if (b) { picbad++; dotsbad += b; unexp += u; worst = std::max(worst, b); note("picture %ld: %ld dots differ, %ld also from the one before, first x %d y %d\n", k, b, u, fx, fy); } else picok++;
				}
				pend = false; shown = img;
			}
			img.clear();
			if (fr % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
		}
		pvb = vbl;
	}
	auto spread = [&](std::map<ll, long> &h) { if (h.empty()) return std::string("none"); std::ostringstream s; s << h.begin()->first << " to " << h.rbegin()->first << " cycles"; ll in = 0, n = 0; for (auto &x : h) { n += x.second; if (!x.first) in += x.second; } s << ", " << in << " of " << n << " in the same cycle"; return s.str(); };
	fprintf(res, "pictures %ld, %.1f s, switches %02x, interrupts of %s\n", fr, clk / (double)CLK, (unsigned)t->in_dsw, cmp ? "MAME" : "the board");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "all lines %lld to %lld clocks, all pictures %lld to %lld clocks, %ld vertical syncs\n", hmn, hmx, vmn, vmx, nvs);
	fprintf(res, "interrupts taken %ld, came while the last one waited %ld; watchdog %ld; credits %ld, coin counters %ld %ld; sound %d to %d of 32767; port A %02x\n", acks, lost, bites, cred, cnt[0], cnt[1], low, peak, (unsigned)B(port_a));
	if (cmp) {
		fprintf(res, "port writes and answers %ld of %zu, different %ld, time of writes %s; interrupts %zu\n", wm, nmm, wmbad, spread(hm).c_str(), nmi);
		fprintf(res, "memory at each picture: equal %ld, different %ld\n", ramok, rambad);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots, of these unlike the picture before too %lld\n", picok, picframes, picbad, worst, dotsbad, unexp);
		fprintf(res, "after the start-up test (picture 260): equal %ld of %ld; dots of the others that are neither MAME's picture before nor after: %lld\n", late - latebad, late, lateu);
	}
	auto list = [&](const char *n, auto &m) { fprintf(res, "%s:", n); int k = 0; for (auto &x : m) if (k++ < 12) { std::ostringstream q; q << x.first; fprintf(res, " %s x%ld,", q.str().c_str(), x.second); } fprintf(res, "\n"); };
	list("length of line syncs in clocks", hw); list("length of picture syncs in clocks", vw); list("line syncs from picture sync to picture sync", vln); fprintf(res, "line sync at least %lld clocks after the picture and %lld before it\n", mingap, mintail);
	if (mseed) fprintf(res, "position changed %lld times\n", nmove); if (pseed) list("pause", ppt);
	if (pseed) fprintf(res, "pauses %lld, asked for %.1f s in all\n", npause, ptime / (double)CLK);
	fprintf(res, "letters:"); for (auto &x : cards) fprintf(res, " %04x:%ld", x.first, x.second); fprintf(res, "\n");
	fclose(res); fclose(dif); if (au) fclose(au); if (lg) fclose(lg); return 0;
}
