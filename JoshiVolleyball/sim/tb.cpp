// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it, with the clocks, picture rate and interrupts of MAME
//   script=<file>   "frame port mask 0|1", the same file as for MAME
//   d1=<hex> d2=<hex> switches, turn=1 hadj= vadj= smp=<0|1> as=<0|1> mdiv=<n> main processor 9 MHz / n
//   shot=<n,n,..|every:n> pictures, maz=1 also MAME's, wav=1 sound, log=1 writes, rst=<n> reset at picture n, beat=<n> moves the second processor's NMI (-264: as in the FPGA), trace=<n> tracen=<n> the second processor's fetches in n pictures, pauses=<seed> random pauses
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vjosvolly_board.h"
#include "Vjosvolly_board___024root.h"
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
#define B(x) r->josvolly_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
struct Ev { ll c; unsigned a, d; };
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0x18c00); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = num("as", cmp);
	std::deque<Ev> mm[2]; long mf = 0; FILE *mp = 0, *mr = 0; size_t nmm[2] = {0, 0};
	if (cmp) {
		FILE *l = popen(("gzip -dc " + o["mame"] + "/log.gz").c_str(), "r"); char s[100];
		while (fgets(s, 100, l)) { char t; ll c; unsigned a, d; if (sscanf(s, "%c %lld %x %x", &t, &c, &a, &d) != 4) continue; if (t == 'F') mf++; else mm[t == 's'].push_back({c, a, d}); }
		pclose(l); for (int i = 0; i < 2; i++) nmm[i] = mm[i].size(); if (!mf) return 2;
		if (num("pix", 1)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r");
	}
	struct S { char p; unsigned k; int v; }; std::multimap<long, S> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); if (!s) return 2; std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> v) sc.insert({fr, {n[0], k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto *t = new Vjosvolly_board; auto *r = t->rootp;
	auto tick = [&]() { bool c = t->m_step, e = t->s_step; t->clk = 0; t->m_clk = 0; t->s_clk = 0; t->eval(); t->clk = 1; t->m_clk = c; t->s_clk = e; t->eval(); };
	bool turn = num("turn", 0); u8 key[3] = {0, 0, 0}; long rst = num("rst", -1);
	t->as_mame = as; t->main_div = num("mdiv", as ? 2 : 3); t->turn = turn; t->u1_wait = num("w1", as ? 150 : 0); t->u2_wait = num("w2", as ? 150 : 0); t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause_in = 0; t->reset = 1; t->samples = num("smp", !as);
	t->dsw1 = num("d1", 255, 16); t->dsw2 = num("d2", 255, 16); t->in_a = t->in_b = t->in_c = 255;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 100; i++) tick();
	// MAME starts with the blanking. lead: clocks the processors get before that
	B(timing__DOT__h) = 0; B(timing__DOT__v) = 0; t->reset = 0;
	while (r->josvolly_board__DOT__rst_n == 0) tick();
	for (int i = num("lead", 0); i > 0; i--) tick();
	B(timing__DOT__h) = 383; B(timing__DOT__v) = 239; B(ddiv) = 2; B(udiv1) = num("u1", 0); B(udiv2) = num("u2", 0); B(beat) = (B(beat) + num("beat", 0)) & 8191;
	auto &w1 = B(work__DOT__mem); auto &w2 = B(vidwork__DOT__mem); auto &w3 = B(vram__DOT__mem); auto &w4 = B(sub_ram__DOT__mem);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0, *lg = num("log", 0) ? fopen((p + ".log").c_str(), "w") : 0;
	long ndif = 0; auto note = [&](const char *fmt, auto... a) { if (ndif++ < 400) fprintf(dif, fmt, a...); };
	ll clk = 0, acc = 0, base = 0; const ll CLK = 18000000;
	long wm[2] = {0, 0}, wbad[2] = {0, 0}; std::map<ll, long> hm[2];
	long fr = 0, ramok = 0, rambad = 0, stk = 0, picok = 0, picbad = 0, worst = 0, badsize = 0, picframes = 0; ll dotsbad = 0;
	long ints = 0, late = 0, cnt[2] = {0, 0}, ends = 0, flips = 0; u8 pcnt = 3; int peak = 0, low = 0;
	bool pint = 0, idle = true, inint = false; ll workstart = 0, wmax = 0, wsum = 0, wn = 0; long over = 0;
	const int N = 57344, RN = 9216;
	std::vector<unsigned> img, curm; std::vector<u8> mraw(57344 * 4), mram(RN);
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; u8 &x = key[s.p - 'A']; x = s.v ? x | s.k : x & ~s.k; } t->in_a = ~key[0]; t->in_b = ~key[1]; t->in_c = ~key[2]; };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { unsigned c = m[(223 - x) * 256 + y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0, hmn = 1e9, hmx = 0, vmn = 1e9, vmx = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0, nvs = 0;
	bool started = false; int hold = 0;
	ll pseed = num("pauses", 0), pnext = pseed ? 3000000 : -1, npause = 0, paused = 0; srand(pseed);
	while (fr < frames) {
		if (clk == pnext) { t->pause_in = !t->pause_in; npause += t->pause_in; pnext = clk + 1000 + rand() % (t->pause_in ? 6000000 : 15000000); }
		if (B(pause)) paused++;
		int who = -1; unsigned a = 0, d = 0;
		if (B(mou)) { who = 0; a = B(ma) & 255; d = B(mdo); }
		else if (B(mwr) && B(ma) >= 0xA980 && B(ma) <= 0xAB00) { who = 0; a = B(ma); d = B(mdo); }
		for (int pass = 0; pass < 2; pass++) {
			if (pass) { who = -1; if (B(sou)) { who = 1; a = B(sa) & 255; d = B(sdo); } else if (B(swr) && B(sa) >= 0x8000 && B(sa) <= 0xA001) { who = 1; a = B(sa); d = B(sdo); } }
			if (who < 0) continue;
			ll c = clk - base - paused;
			if (lg) fprintf(lg, "%c %lld %x %02x\n", who ? 's' : 'm', c, a, d);
			if (cmp) { auto &q = mm[who]; if (q.empty()) note("write %c %x %02x not in MAME\n", who ? 's' : 'm', a, d); else { Ev e = q.front(); q.pop_front(); if (e.a != a || e.d != d) { wbad[who]++; note("write %c %ld frame %ld ours %lld %x %02x MAME %lld %x %02x\n", who ? 's' : 'm', wm[who], fr, c, a, d, e.c, e.a, e.d); } else hm[who][c - e.c]++; } }
			wm[who]++;
		}
		u8 co = t->counter; for (int i = 0; i < 2; i++) if ((~co & pcnt) >> i & 1) cnt[i]++; pcnt = co;
		if (B(sample_end)) ends++;
		if (B(flip)) flips++;
		// work of the main processor: from an interrupt until it fetches the halt at 00FE again
		bool mi = B(m_int);
		{ static ll tf = num("trace", 0), tn = num("tracen", 5); static bool ps = 1; bool sm1 = B(s_m1) || B(s_mreq); if (tf && lg && ps && !sm1 && fr >= tf && fr < tf + tn) fprintf(lg, "T %lld %04x\n", clk - base, (unsigned)B(sa)); ps = sm1; }
		{ static bool pm = 1; bool mm1 = B(m_m1) || B(m_mreq); unsigned a = B(ma); if (lg && pm && !mm1 && (a == 0x38 || a == 0x45 || a == 0xFE || a == 0x246 || a == 0x648)) fprintf(lg, "R%x %lld R %02x\n", a, clk - base, (unsigned)B(maincpu__DOT__u0__DOT__refresh_q)); pm = mm1; }
		if (mi && !pint) { ints++; if (!idle) late++; else { workstart = clk; idle = false; } } pint = mi;
		if (!mi && !B(m_m1) && !B(m_mreq) && B(ma) == 0xFE && !idle) { idle = true; ll w = clk - workstart; wmax = std::max(wmax, w); wsum += w; wn++; }
		bool pe = B(vbl_start);
		if (pe) {
			if (!started) base = clk; else {
				long k = fr;
				if (cmp && k < mf) {
					if (mr && fread(mram.data(), 1, RN, mr) == (size_t)RN) {
						long b = 0, st = 0;
						for (int i = 0; i < RN; i++) {
							u8 q = i < 4096 ? w1[i] : i < 6144 ? w2[i - 4096] : i < 8192 ? w3[i - 6144] : w4[i - 8192];
							if (q != mram[i]) { bool sk = (i >= 0xF80 && i < 0x1000) || i >= RN - 64; sk ? st++ : b++; if (!sk) note("memory frame %ld %04x ours %02x MAME %02x\n", k, i < 4096 ? 0x9000 + i : i < 6144 ? 0xA000 + i - 4096 : i < 8192 ? 0xB000 + i - 6144 : 0x4000 + i - 8192, q, mram[i]); }
						}
						b ? rambad++ : ramok++; if (st) stk++;
					}
				}
			}
			apply(started ? fr : -1); 
		}
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; unsigned g = t->rgb, dot = ((g >> 8 & 15) * 17) << 16 | ((g >> 4 & 15) * 17) << 8 | (g & 15) * 17; tick(); clk++;
		if (ce) { int m = (short)t->audio; if (fr > 60) { peak = std::max(peak, m); low = std::min(low, m); } }
		if (au && started && (acc += 48000) >= CLK) { acc -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		if (pe) { if (started) fr++; started = true; }
		// The start-up waits for the 8741s in loops, and the random numbers come from the refresh counter, which counts them. radd: set that right once;
		// slip: clocks the processor waits then, for the same phase against the interrupts
		if (pe && started && fr == num("rat", 125)) { auto &q = B(maincpu__DOT__u0__DOT__refresh_q); q = (q & 128) | ((q + num("radd", as ? 4 : 0)) & 127); hold = num("slip", as ? 32 : 0) * 4; }
		t->m_hold = hold > 0; if (hold > 0) hold--;
		if (pe && fr == rst) t->reset = 1; if (pe && fr == rst + 3) t->reset = 0;
		if (!ce) continue;
		if (hb && !phb) hbs = clk; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; if (fr > 2) { hmn = std::min(hmn, hsp); hmx = std::max(hmx, hsp); } } if (!hsy && phs) hsw = clk - hs0;
		if (vsy && !pvs) { vsp = clk - vs0; vs0 = clk; nvs++; if (fr > 2) { vmn = std::min(vmn, vsp); vmx = std::max(vmx, vsp); } } if (!vsy && pvs) vsw = clk - vs0; phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(dot); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != (size_t)N) { if (fr > 1) badsize++; }
			else {
				if (turn && !num("noturn", 0)) std::reverse(img.begin(), img.end());
				// This picture shows the state at MAME's call number fr - 2; MAME's picture for it comes with that call or one later
				long k = fr - 2;
				if (lg) { static std::vector<unsigned> old; long df = 0; if (old.size() == img.size()) for (int i = 0; i < N; i++) df += old[i] != img[i]; old = img; fprintf(lg, "P %ld %ld\n", fr, df); }
				if (shots.count(k) || (every && k % every == 0)) ppm(p + "_" + std::to_string(k) + ".ppm", img);
				if (cmp && mp && k < mf) {
					while (picframes <= k + num("pl", 1)) { if (fread(mraw.data(), 1, N * 4, mp) != (size_t)N * 4 && fread(mraw.data(), 1, 1, mp) == 0) { picframes = -1; break; } picframes++; }
					if (picframes < 0) mp = 0; else {
						curm.resize(N); for (int i = 0; i < N; i++) { u8 *q = &mraw[i * 4]; curm[i] = q[0] | q[1] << 8 | q[2] << 16; }
						if (num("maz", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", curm);
						long b = 0; int fx = -1, fy = -1; for (int i = 0; i < N; i++) if (img[i] != curm[i]) { b++; if (fx < 0) { fx = i & 255; fy = i >> 8; } }
						if (b) { picbad++; dotsbad += b; worst = std::max(worst, b); note("picture %ld: %ld dots differ, first x %d y %d ours %06x MAME %06x\n", k, b, fx, fy + 16, img[fy * 256 + fx], curm[fy * 256 + fx]); } else picok++;
					}
				}
			}
			img.clear();
			if (fr % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
		}
		pvb = vbl;
	}
	auto spread = [&](std::map<ll, long> &h) { ll n = 0; for (auto &x : h) n += x.second; if (!n) return std::string("none"); std::ostringstream s; ll in = 0; for (auto &x : h) if (std::abs(x.first) <= 360) in += x.second; s << h.begin()->first / 18. << " to " << h.rbegin()->first / 18. << " us, " << in << " of " << n << " within 20 us"; return s.str(); };
	fprintf(res, "pictures %ld, %.1f s, switches %02x %02x, timing %s, main processor %.2f MHz\n", fr, (clk - base) / (double)CLK, (unsigned)t->dsw1, (unsigned)t->dsw2, as ? "MAME" : "board", 9. / t->main_div);
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "all lines %lld to %lld clocks, all pictures %lld to %lld clocks, %ld vertical syncs\n", hmn, hmx, vmn, vmx, nvs);
	if (pseed) fprintf(res, "pauses %lld, %.1f s in all; the times in the log leave them out\n", npause, paused / (double)CLK);
	fprintf(res, "main interrupts %ld, still at work at %ld of them, work mean %.2f ms longest %.2f ms; sound pieces ended %ld; sound %d to %d; coin counters %ld %ld; flipped %.1f s\n", ints, late, wn ? wsum / 18000. / wn : 0., wmax / 18000., ends, low, peak, cnt[0], cnt[1], flips / (double)CLK);
	if (cmp) {
		for (int i = 0; i < 2; i++) fprintf(res, "%s writes %ld of %zu, different %ld, time %s\n", i ? "second processor" : "main processor", wm[i], nmm[i], wbad[i], spread(hm[i]).c_str());
		fprintf(res, "memory at each picture: equal %ld, different %ld (stacks different %ld)\n", ramok, rambad, stk);
		fprintf(res, "pictures: equal %ld, different %ld, worst %ld dots, all %lld dots\n", picok, picbad, worst, dotsbad);
	}
	fclose(res); fclose(dif); if (au) fclose(au); if (lg) fclose(lg); return 0;
}
