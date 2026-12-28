// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it, frame and tempo as in MAME
//   script=<file>   "frame port mask 0|1" or "frame W address number", the same file as for MAME
//   pauses=<seed> random pauses; hash=1 a number for the memory at each picture
//   pdump=1 every picture, turned back when turn=1, to <prefix>.rgb.gz, and what changed while it was drawn to <prefix>.chg
//   still=1 after each picture of the game the same one again, without the game running (last number in <prefix>.chg: 1)
//   wlog=<n> what is written to the video RAM while picture n is drawn, to <prefix>.dif
//   rgeo=<n> n random changes of the position settings, every sync pulse measured
//   coins=<n> each coin button held 0.02, 0.1, 0.5 and 2 s, n times, at random moments
//   follow=1 the sound processor gets each interrupt and each command flag when MAME's got them (log with SND=1)
//   geo=1  all 256 values of the position settings, sync measured for each
//   phase=<n> cycles by which the sound timer is ahead
//   dsw=<hex> turn=1 hadj= vadj=   shot=<n,n,..|every:n>  wav=1  slog=1 all writes to the sound chips and the ports  as=<0|1> timing of MAME
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vboard.h"
#include "Vboard___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->board__DOT__##x
#ifndef DOT
#define DOT 3
#endif
typedef unsigned char u8; typedef long long ll;
struct Ev { ll c; unsigned a, d; };
static u8 prom[256];
// the colour MAME gives to a dot
static unsigned rgb(unsigned p) {
	unsigned i = p & 0x200 ? 7 : (p & 7) ? (p & 255) : p & 0x100 ? 0x39 : 0; if (!(i & 7)) return 0;
	u8 v = prom[i]; return (v >> 3 & 7) << 21 | (v & 7) << 13 | (v >> 6) << 6;
}
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0x11900); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f); memcpy(prom, &rom[0x11800], 256);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = num("as", cmp);
	std::deque<Ev> mm, ms, mq; std::deque<ll> mi; std::vector<ll> mf; FILE *mp = 0, *mr = 0;
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { char t; ll c; unsigned a, d; if (sscanf(s.c_str(), "%c %lld %x %x", &t, &c, &a, &d) != 4) continue; if (t == 'm') mm.push_back({c, a, d}); else if (t == 'i') mi.push_back(c); else if (t == 'r') { if (a == 0x940f) mq.push_back({c, a, d}); else if (a == 0x900f) mq.push_back({c, a, d}); } else if (t == 's') ms.push_back({c, a, d}); else mf.push_back(c); }
		if (num("pix", 1)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r");
	}
	size_t nmm = mm.size(), nms = ms.size();
	struct S { std::string p; unsigned k; int v; }; std::multimap<long, S> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> v) sc.insert({fr, {n, k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto *t = new Vboard; auto *r = t->rootp;
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	bool turn = num("turn", 0);
	t->as_mame = as; t->turn = turn; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->reset = 1;
	u8 dsw = num("dsw", 0, 16) & 63, p1 = 0, p2 = 0; t->in_9000 = 0xff; t->in_9400 = 0xc0 | dsw;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; tick();
	// MAME starts at the end of a picture
	B(timing__DOT__h) = 0; B(timing__DOT__v) = 240; B(timing__DOT__extra) = 0; B(pdiv) = 0; B(cdiv) = 0; B(half) = 0; B(aacc) = 0; B(ediv) = 0; t->reset = 0; long phase = num("phase", 0);
	auto &wram = B(ram__DOT__mem); auto &vram = B(videoram__DOT__mem); auto &aram = B(sound__DOT__ram__DOT__mem); auto &iram = B(sound__DOT__iram__DOT__mem);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *sl = num("slog", 0) ? fopen((p + ".log").c_str(), "w") : 0, *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0;
	long ndif = 0, nds = 0; auto note = [&](const char *fmt, auto... a) { if (fmt[0] == 's' ? nds++ < 60 : ndif++ < 400) fprintf(dif, fmt, a...); };
	ll clk = 0, cyc = 0, acc = 0; const ll CLK = 6144000 * DOT;
	long wm = 0, ws = 0, wmbad = 0, wsbad = 0; ll tm = 0, ts = 0; std::map<ll, long> hm, hs;
	long fr = 0, ramok = 0, rambad = 0, stk = 0, picok = 0, picbad = 0, worst = 0, mem_ok = 0, badsize = 0, picframes = 0; ll dotsbad = 0, unexp = 0;
	long ticks = 0, lost = 0, vb = 0, vblost = 0; long coins[2] = {0, 0}; ll nmi0 = 0, hmax = 0, htot = 0, hn = 0; unsigned peak = 0;
	std::vector<unsigned> img, prevm, curm(57344); std::vector<u8> mraw(229376), mram(7296); std::vector<unsigned> shown;
	std::vector<ll> written(0x1000, -1); (void)written;
	std::set<unsigned> scr_seen; long spriteclip = 0, maxspr = 0; std::map<unsigned, long> other;
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; if (s.p == "W") continue; u8 &w = s.p == "P1" ? p1 : p2; w = s.v ? w | s.k : w & ~s.k; } t->in_9000 = 0xff ^ p1; t->in_9400 = (0xc0 ^ p2) | dsw; };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { unsigned c = m[(223 - x) * 256 + y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	// geometry of the output
	ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0;
	if (long N = num("rgeo", 0)) {
		unsigned x = 12345; auto R = [&](unsigned m) { x = x * 1103515245u + 12345u; return (x >> 8) % m; };
		long hp = 0, vp = 0, hbad = 0, vbad = 0, gap = 0, vgap = 0, vis = 0, pics = 0, picbad = 0, un = 0, in_h = 0, in_v = 0; ll c = 0, hs = 0, vs = 0, next = 0, seen = 0; bool ph = t->hsync, pv = t->vsync, pvb = t->vblank, first = true;
		int warm = 0; unsigned long long hold = 0; auto pack = [&]() { return (unsigned long long)t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync; };
		for (long k = 0; k < N || c < next + 384LL * 264 * DOT * 2;) {
			if (k < N && c >= next) { t->h_adj = R(16); t->v_adj = R(16); in_h += t->hsync; in_v += t->vsync; k++; next = c + 1 + R(384 * 264 * DOT * 3 / 2); }
			bool ce = t->ce_pix; if (ce && c > 100 && pack() != hold) un++; tick(); c++; if (ce) hold = pack();
			bool h = t->hsync, v = t->vsync, vb = t->vblank;
			if (h && !ph) { if (hp && (c - hs < (384 - 31) * DOT || c - hs > (384 + 31) * DOT)) gap++; hs = c; hp++; }
			if (!h && ph && c - hs != 32 * DOT) hbad++;
			if (v && !pv) { if (vp && (c - vs < (264 - 15) * 384 * DOT || c - vs > (264 + 16) * 384 * DOT)) vgap++; vs = c; vp++; }
			if (!v && pv && c - vs != 8 * 384 * DOT) vbad++;
			if ((h || v) && !t->hblank && !vb) vis++;
			if (ce && !t->hblank && !vb) seen++;
			if (vb && !pvb) { if (warm++) { pics++; if (seen != 57344) picbad++; } seen = 0; }
			ph = h; pv = v; pvb = vb;
		}
		fprintf(res, "position changes %ld (%ld during a line sync, %ld during a picture sync), line syncs %ld, not whole %ld, badly spaced %ld; picture syncs %ld, not whole %ld, badly spaced %ld\n", N, in_h, in_v, hp, hbad, gap, vp, vbad, vgap);
		fprintf(res, "sync inside the picture %ld clocks, pictures %ld, not 256 x 224 %ld; outputs changed between two ce_pix %ld times\n", vis, pics, picbad, un); fclose(res); return 0;
	}
	struct CE { ll c; int b, d; bool on; }; std::vector<CE> ce_; size_t cei = 0; long cn[2][4] = {}, cg[2][4] = {}, cbad = 0; int before = -1; ll check = -1;
	if (long N = num("coins", 0)) { unsigned x = 777; auto R = [&](unsigned m) { x = x * 1103515245u + 12345u; return (x >> 8) % m; }; static const double D[4] = {.02, .1, .5, 2}; ll c = 12 * CLK; for (long i = 0; i < N; i++) for (int d = 0; d < 4; d++) for (int b = 0; b < 2; b++) { c += CLK / 5 + R(CLK / 20); ce_.push_back({c, b, d, true}); c += (ll)(D[d] * CLK); ce_.push_back({c, b, d, false}); } }
	auto cred = [&]() { return (wram[0xcd] >> 4) * 10 + (wram[0xcd] & 15); };
	if (num("geo", 0)) {
		// every setting for four pictures, the last two are measured between two starts of the vertical sync
		long good = 0;
		for (int ha = -8; ha < 8; ha++) for (int va = -8; va < 8; va++) {
			t->h_adj = ha & 15; t->v_adj = va & 15; int vs = 0; bool ph = t->hsync, pv = t->vsync; ll c = 0, hl = -1, vl = -1, hw = 0; long bad = 0, n = 0, lines = 0, seen = 0;
			while (vs < 5) {
				tick(); c++; bool h = t->hsync, v = t->vsync, m = vs >= 2 && vs < 4;
				if (h && !ph) { if (m) { n++; if (hl >= 0 && c - hl != 384 * DOT) bad++; } hl = c; if (vs >= 2) lines++; }
				if (!h && ph && m && hl >= 0 && c - hl != 32 * DOT) bad++;
				if (m && (h || v) && !t->hblank && !t->vblank) bad++;
				if (m && t->ce_pix && !t->hblank && !t->vblank) seen++;
				if (v && !pv) { vs++; if (vs >= 3 && vs < 5 && c - vl != 384 * 264 * DOT) bad++; vl = c; }
				if (!v && pv && m && c - vl != 384 * 8 * DOT) bad++;
				ph = h; pv = v;
			}
			if (n != 528 || seen != 2 * 57344) bad++;
			if (bad) fprintf(res, "H %d V %d: %ld faults, %ld lines, %ld dots\n", ha, va, bad, n, seen); else good++;
		}
		fprintf(res, "position settings with whole sync and whole picture: %ld of 256\n", good); fclose(res); return 0;
	}
	FILE *pd = num("pdump", 0) ? popen(("gzip -1 > " + p + ".rgb.gz").c_str(), "w") : 0, *pc = pd ? fopen((p + ".chg").c_str(), "w") : 0; long cv = 0, cl = 0, cb = 0; unsigned blink_old = 0;
	int hwait = 0; long hfr = 0; ll hcyc = 0;
	bool still = num("still", 0), is_still = false, was_still = false; long wlog = num("wlog", -1);
	unsigned rnd = num("pauses", 0); ll pnext = rnd ? 5000000 : -1; long npause = 0, pclk = 0; auto rand_ = [&]() { rnd = rnd * 1103515245u + 12345u; return (rnd >> 8) & 0xffff; };
	FILE *hf_ = num("hash", 0) ? fopen((p + ".hash").c_str(), "w") : 0;
	bool started = false; bool pend = false;
	bool follow = num("follow", 0); long nint = 0, nfl = 0; ll firsts = -1; double lasts = 0;
	unsigned dot_new = 0; unsigned long long held = 0; long unstable = 0; long pcoin = 0;
	while (fr < frames) {
		if (follow) {
			B(sound__DOT__div) = 0;
			// the vector is read 12 cycles of the 6802 after the interrupt is taken
			if (!mi.empty() && cyc >= mi.front() - 30) { B(sound__DOT__hold) = 1; mi.pop_front(); nint++; }
			while (!mq.empty() && cyc > mq.front().c + 45) { mq.pop_front(); nfl++; }
			if (!mq.empty()) B(sound__DOT__cmd_f) = mq.front().d >> 1 & 1;
		}
		if (check >= 0 && clk >= check) { int a = cred(); auto &e = ce_[cei - 1]; cn[e.b][e.d]++; if ((a + 100 - before) % 100 == 1) cg[e.b][e.d]++; else { cbad++; note("coin %d held %d: credits %d to %d\n", e.b + 1, e.d, before, a); } check = -1; }
		if (cei < ce_.size() && clk >= ce_[cei].c) { auto &e = ce_[cei++]; u8 m = e.b ? 0x40 : 0x80; if (e.on) { if (cred() > 90) wram[0xcd] = 0; before = cred(); p1 |= m; } else { p1 &= ~m; check = clk + CLK / 10; } t->in_9000 = 0xff ^ p1; }
		if (ce_.size() && cei == ce_.size() && check < 0) break;
		if (phase && !B(sound__DOT__clr) && fr == 0 && clk == 400) { B(sound__DOT__div) = (B(sound__DOT__div) + phase) & 2047; phase = 0; }
		// what the processors did in the last clock
		if (B(cen_p)) cyc++;
		if (B(w_b4) || B(w_b8) || (B(w_ppi) && (B(ma) & 3) < 2)) {
			unsigned a = B(ma), d = B(mdo); ll c = cyc;
			if (sl) fprintf(sl, "m %lld %04x %02x\n", c, a, d);
			if (a == 0xb400) { if (!(d & 1)) nmi0 = c; else if (nmi0) { ll n = c - nmi0; hmax = std::max(hmax, n); htot += n; hn++; nmi0 = 0; } }
			if (a == 0xb401 || a == 0xb402) { if (d) coins[a & 1]++; }
			if (cmp) { if (mm.empty()) note("write %04x %02x not in MAME\n", a, d); else { Ev e = mm.front(); mm.pop_front(); if (e.a != a || e.d != d) { wmbad++; note("main write %ld frame %ld ours %lld %04x %02x MAME %lld %04x %02x\n", wm, fr, c, a, d, e.c, e.a, e.d); } else { hm[c - e.c]++; } } }
			wm++;
		}
		else if (B(mwr) && !((B(ma) & 0xf800) == 0x8000 || (B(ma) & 0xf000) == 0xa000 || B(ma) == 0x8803)) other[B(ma)]++;
		if (B(sound__DOT__w) && ((B(sound__DOT__a) & 0xf800) == 0x9000 || (B(sound__DOT__a) & 0xe000) == 0x6000)) {
			unsigned a = B(sound__DOT__a), d = B(sound__DOT__dout);
			if (sl) fprintf(sl, "s %lld %04x %02x\n", cyc, a, d);
			if (cmp) { if (ms.empty()) note("sound write %02x %02x not in MAME\n", a, d); else { Ev e = ms.front(); ms.pop_front(); if (e.a != a || e.d != d) { wsbad++; if (firsts < 0) firsts = ws, lasts = cyc / 3072000.; note("sound write %ld frame %ld ours %lld %04x %02x MAME %lld %04x %02x\n", ws, fr, cyc, a, d, e.c, e.a, e.d); } else hs[cyc - e.c]++; } }
			ws++;
		}
		if (pd && B(timing__DOT__v) >= 14 && B(timing__DOT__v) < 240) { if (B(mwr) && (B(ma) & 0xf000) == 0xa000) cv++; if (B(w_b4) || B(w_b8)) cl++; if (B(background__DOT__blink) != blink_old) cb++; }
		blink_old = B(background__DOT__blink);
		if (fr == wlog && B(mwr) && (B(ma) & 0xf000) == 0xa000) note("line %d dot %d: %04x %02x\n", B(timing__DOT__v), B(timing__DOT__h), B(ma), B(mdo));
		bool toggle = false; if (B(picture_end)) { was_still = is_still; is_still = t->pause; toggle = still; }
		if (B(sound__DOT__tick)) { ticks++; if (B(sound__DOT__timer_f)) lost++; }
		bool pe = B(frame); if (pe) { vb++; if (!(B(b4) & 1) || B(nmi)) vblost++; }
		if (pnext >= 0 && clk >= pnext) { t->pause = !t->pause; if (t->pause) { npause++; if (p1 & 0xc0) pcoin++; } pnext = clk + (ll)(rand_() + 1) * (t->pause ? 40 : 200); }
		if (t->pause) pclk++;
		// two clocks later: a write of the processor that is under way is then in the memory, with or without a pause
		if (hwait && !--hwait) { unsigned long long q = 1469598103934665603ull; auto add = [&](u8 b) { q = (q ^ b) * 1099511628211ull; }; for (int i = 0; i < 2048; i++) add(wram[i]); for (int i = 0; i < 4096; i++) add(vram[i]); for (int i = 0; i < 1024; i++) add(aram[i]); for (int i = 0; i < 128; i++) add(iram[i]); fprintf(hf_, "%ld %lld %016llx\n", hfr, hcyc, q); }
		if (pe && hf_) { hwait = 2; hfr = fr; hcyc = cyc; }
		if (!started || pe) {
			// the memory as MAME sees it at the end of a picture; its first call is one picture after the start
			if (started) {
				long k = fr;   // number of MAME's call
				if (cmp && k < (long)mf.size()) {
					if (mr && fread(mram.data(), 1, 7296, mr) == 7296) {
						long b = 0, st = 0;
						for (int i = 0; i < 7296; i++) { u8 q = i < 2048 ? wram[i] : i < 6144 ? vram[i - 2048] : i < 7168 ? aram[i - 6144] : iram[i - 7168]; if (q != mram[i]) { bool sk = (i >= 0x700 && i < 0x800) || (i >= 7168 + 0x50); sk ? st++ : b++; if (!sk) note("memory frame %ld %04x ours %02x MAME %02x\n", k, i, q, mram[i]); } }
						b ? rambad++ : ramok++; if (st) stk++;
					}
					if (mp && fread(mraw.data(), 1, 229376, mp) == 229376) {
						std::vector<unsigned> m(57344); for (int i = 0; i < 57344; i++) m[i] = mraw[i*4] | mraw[i*4+1] << 8 | mraw[i*4+2] << 16;
						if (num("maz", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", m);
						prevm.swap(curm); curm.swap(m); pend = true;
					}
				}
			}
			if (started) { auto q = sc.equal_range(fr); for (auto i = q.first; i != q.second; ++i) if (i->second.p == "W") wram[i->second.k & 0x7ff] = i->second.v; }
			apply(started ? fr - 1 : -2);     // MAME gives an input to the program one picture later
		}
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; unsigned real = t->rgb, dot = dot_new; auto pack = [&]() { return (unsigned long long)t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync; }; if (ce) { dot_new = B(shot) << 9 | B(fixed) << 8 | B(pen); if (started && clk > 100 && pack() != held) unstable++; } tick(); if (ce) held = pack(); clk++; if (toggle) t->pause = !t->pause;
		peak = std::max<unsigned>(peak, (unsigned)B(sound__DOT__sum));
		if (au && (acc += 48000) >= CLK) { acc -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		started = true;
		if (pe) fr++;
		if (!ce) continue;
		if (hb && !phb) hbs = clk; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; } if (!hsy && phs) hsw = clk - hs0;
		if (vsy && !pvs) { vsp = clk - vs0; vs0 = clk; } if (!vsy && pvs) vsw = clk - vs0; phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(cmp ? rgb(dot) : real); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != 57344) { if (fr > 1) badsize++; }
			else {
				if (turn) std::reverse(img.begin(), img.end());
				long k = fr - 1;
				if (pd) { std::vector<u8> o3(172032); for (int i = 0; i < 57344; i++) { o3[i*3] = img[i] >> 16; o3[i*3+1] = img[i] >> 8; o3[i*3+2] = img[i]; } fwrite(o3.data(), 1, o3.size(), pd); fprintf(pc, "%ld %ld %ld %ld %d\n", k, cv, cl, cb, was_still); cv = cl = cb = 0; }
				if (shots.count(k) || (every && k % every == 0)) ppm(p + "_" + std::to_string(k) + ".ppm", img);
				// MAME hands out at call k the picture it made one before
				if (cmp && pend && shown.size() == 57344) {
					long b = 0, u = 0; int fx = -1, fy = -1; for (int i = 0; i < 57344; i++) if (shown[i] != curm[i]) { b++; if (fx < 0) { fx = i & 255; fy = i >> 8; } if (prevm.size() != 57344 || shown[i] != prevm[i]) u++; }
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
	fprintf(res, "pictures %ld, %.1f s, switches %02x, timing %s\n", fr, clk / (double)CLK, dsw, as ? "MAME" : "board");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "frame interrupts %ld (missed %ld), handler mean %lld longest %lld cycles; sound ticks %ld (missed %ld); sound peak %u of 32767; coin counters %ld %ld\n", vb, vblost, hn ? htot / hn : 0, hmax, ticks, lost, peak, coins[1], coins[0]);
	if (cmp) {
		fprintf(res, "main writes %ld of %zu, different %ld, time %s\n", wm, nmm, wmbad, spread(hm).c_str());
		fprintf(res, "sound chip writes %ld of %zu, different %ld, time %s\n", ws, nms, wsbad, spread(hs).c_str());
		if (firsts < 0) fprintf(res, "sound chip writes: no difference\n"); else fprintf(res, "sound chip writes: first difference at write %lld, %.2f s, picture %ld\n", firsts, lasts, (long)(lasts * 60));
		if (follow) fprintf(res, "followed %ld interrupts and %ld flags of MAME; still waiting %zu and %zu\n", nint, nfl, mi.size(), mq.size());
		fprintf(res, "memory at each picture: equal %ld, different %ld (stack different %ld)\n", ramok, rambad, stk);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots, of these unlike the picture before too %lld\n", picok, picframes, picbad, worst, dotsbad, unexp);
	}
	if (npause) fprintf(res, "pauses asked for %ld (%ld with a coin button down), together %.1f s\n", npause, pcoin, pclk / (double)CLK);
	fprintf(res, "picture outputs changed between two ce_pix %ld times\n", unstable);
	if (ce_.size()) for (int b = 0; b < 2; b++) fprintf(res, "coin %d: one credit for %ld of %ld presses of 0.02 s, %ld of %ld of 0.1 s, %ld of %ld of 0.5 s, %ld of %ld of 2 s\n", b + 1, cg[b][0], cn[b][0], cg[b][1], cn[b][1], cg[b][2], cn[b][2], cg[b][3], cn[b][3]);
	fprintf(res, "other writes:"); for (auto &x : other) fprintf(res, " %04x:%ld", x.first, x.second); fprintf(res, "\n");
	fclose(res); fclose(dif); if (au) fclose(au); if (sl) fclose(sl); if (hf_) fclose(hf_); if (pd) { pclose(pd); fclose(pc); } return 0;
}
