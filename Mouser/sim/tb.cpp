// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it, frame and tempo as in MAME
//   script=<file>   "frame port mask 0|1", the same file as for MAME
//   dsw=<hex> hard=<0|1> turn=1 hadj= vadj=   shot=<n,n,..|every:n>  wav=1  as=<0|1> timing of MAME
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vmouser_board.h"
#include "Vmouser_board___024root.h"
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
#define B(x) r->mouser_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
struct Ev { ll c; unsigned a, d; };
static unsigned rgb(u8 p) {
	int R = (p & 1) * 0x21 + (p >> 1 & 1) * 0x47 + (p >> 2 & 1) * 0x97, G = (p >> 3 & 1) * 0x21 + (p >> 4 & 1) * 0x47 + (p >> 5 & 1) * 0x97, L = (p >> 6 & 1) * 0x52 + (p >> 7) * 0xad;
	return R << 16 | G << 8 | L;
}
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0xC240); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = num("as", cmp);
	std::deque<Ev> mm, ms, mrnd; std::vector<ll> mf; FILE *mp = 0, *mr = 0;
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { char t; ll c; unsigned a, d; if (sscanf(s.c_str(), "%c %lld %x %x", &t, &c, &a, &d) != 4) continue; if (t == 'm') mm.push_back({c, a, d}); else if (t == 'r') mrnd.push_back({c, a, d}); else if (t == 's') ms.push_back({c, a, d}); else mf.push_back(c); }
		if (num("pix", 1)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r");
	}
	size_t nmm = mm.size(), nms = ms.size();
	struct S { std::string p; unsigned k; int v; }; std::multimap<long, S> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> v) sc.insert({fr, {n, k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto *t = new Vmouser_board; auto *r = t->rootp;
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	bool turn = num("turn", 0);
	t->as_mame = as; t->turn = turn; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->reset = 1;
	t->in_dsw = num("dsw", 0x80, 16); u8 sys = 0xDF | (num("hard", 0) << 5), p1 = 0, p2 = 0; t->in_sys = sys; t->in_p1 = 0; t->in_p2 = 0;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; tick();
	// MAME starts at the end of a picture
	B(timing__DOT__h) = 0; B(timing__DOT__v) = 240; B(timing__DOT__extra) = 0; B(mcnt) = 0; B(pdiv) = 0; B(cacc) = 0; B(half) = 0; B(aydiv) = 0; t->reset = 0;
	auto &wram = B(ram__DOT__mem); auto &vram = B(videoram__DOT__mem), &sram = B(spriteram__DOT__mem), &cram = B(colorram__DOT__mem), &aram = B(sound_ram__DOT__mem);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0;
	long ndif = 0; auto note = [&](const char *fmt, auto... a) { if (ndif++ < 400) fprintf(dif, fmt, a...); };
	ll clk = 0, cyc = 0, acc = 0; const ll CLK = 24576000;
	long wm = 0, ws = 0, wmbad = 0, wsbad = 0; ll tm = 0, ts = 0; std::map<ll, long> hm, hs;
	long fr = 0, ramok = 0, rambad = 0, stk = 0, picok = 0, picbad = 0, worst = 0, mem_ok = 0, badsize = 0, picframes = 0; ll dotsbad = 0, unexp = 0;
	long ticks = 0, lost = 0, vb = 0, vblost = 0; ll nmi0 = 0, hmax = 0, htot = 0, hn = 0; unsigned peak = 0;
	std::vector<unsigned> img, prevm, curm(57344); std::vector<u8> mraw(229376), mram(7168); std::vector<unsigned> shown;
	std::vector<ll> written(0x1000, -1); (void)written;
	std::set<unsigned> scr_seen; long spriteclip = 0, maxspr = 0; std::map<unsigned, long> other;
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; u8 &w = s.p == "P1" ? p1 : s.p == "P2" ? p2 : sys; bool set = s.p == "SYSTEM" ? !s.v : s.v; w = set ? w | s.k : w & ~s.k; } t->in_p1 = p1; t->in_p2 = p2; t->in_sys = sys; };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { unsigned c = m[(223 - x) * 256 + y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	// geometry of the output
	ll vbs = 0, vf = 0, vbe = 0, vback = 0, hback = 0, hse = 0; ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0;
	// log=<file>: every write and picture of the game; pauses=<n> pauses at random moments; coins=1 presses of 20 ms to 2 s
	FILE *lg = o.count("log") ? fopen(o["log"].c_str(), "w") : 0; long npause = num("pauses", 0), pdone = 0; ll pnext = 2 * CLK; srand(num("seed", 1));
	auto rnd32 = [&]() { return (ll)rand() * 32768 + rand(); };
	struct Pr { ll at, len; int slot; }; std::vector<Pr> prs; size_t pi = 0; int cr0 = 0; long cok = 0, cbad = 0; bool down = false; ll startat = 0;
	if (num("coins", 0)) {
		ll a = 2 * CLK; static const int ms[] = {20, 20, 35, 50, 100, 250, 500, 1000, 2000};
		for (int s = 1; s <= 2; s++) for (int m : ms) { a += rnd32() % (CLK / 30); prs.push_back({a, CLK / 1000 * m, s}); a += CLK / 1000 * m + CLK / 4; }
		startat = a; for (int i = 0; i < 40; i++) { a += rnd32() % (CLK / 30); prs.push_back({a, CLK / 50, 1 + (i & 1)}); a += CLK / 50 + CLK / 4; }
	}
	auto credit = [&]() { return (wram[1] >> 4) * 10 + (wram[1] & 15); };
	bool still = false; long npic = 0;      // was the game stopped during this picture?
	bool f57old = false; long rnd = 0, rfix = 0, rbad = 0;
	bool started = false; bool pend = false;
	while (fr < frames) {
		if (pdone < npause && clk >= pnext) { t->pause = !t->pause; if (!t->pause) pdone++; pnext = clk + 1000 + rnd32() % (t->pause ? CLK / 8 : CLK / 6); }
		if (pi < prs.size()) {
			auto &q = prs[pi];
			if (!down && clk >= q.at) { cr0 = credit(); down = true; t->in_sys = sys & ~q.slot; }
			if (down && clk >= q.at + q.len) t->in_sys = sys;
			if (down && clk >= q.at + q.len + CLK / 5) { int n = credit() - cr0; n == 1 ? cok++ : cbad++; if (n != 1) note("coin %zu slot %d %lld ms at %.3f s gave %d\n", pi, q.slot, q.len * 1000 / CLK, q.at / (double)CLK, n); down = false; pi++; }
			// one player starts after the first presses
			if (startat && clk == startat) { startat = 0; sys &= ~4; } else if (!startat && !(sys & 4) && clk > prs[18].at - CLK / 60 + CLK / 30) sys |= 4;
			if (!down) t->in_sys = sys;
		}
		if (lg) { if (B(mwr)) fprintf(lg, "%lld m %04x %02x\n", cyc, B(ma), B(mdo)); if (B(iow)) fprintf(lg, "%lld s %02x %02x\n", cyc, B(sa) & 255, B(sdo)); }
		// what the processors did in the last clock
		// The random number depends on how often the idle loop ran, so on single cycles: take MAME's
		bool f57 = B(ma) == 0x57 && !B(m_m1_n) && !B(m_mreq_n);
		if (f57 && !f57old && !mrnd.empty() && num("rnd", 1)) {
			Ev e = mrnd.front(); mrnd.pop_front(); u8 n = e.a >> 8, tt = e.a, v = e.d - n - tt; rnd++;
			if (wram[0x1a] != tt) rbad++;
			if (wram[0x18] != v || wram[0x19] != n) { rfix++; wram[0x18] = v; wram[0x19] = n; }
		}
		f57old = f57;
		if (B(cen_p)) cyc++;
		if (B(w_latch) && (B(ma) & 7) < 3 || B(w_sound)) {
			unsigned a = B(ma), d = B(mdo); ll c = cyc;
			if ((a & 0xf807) == 0xa000) { if (!(d & 1)) nmi0 = c; else if (nmi0) { ll n = c - nmi0; hmax = std::max(hmax, n); htot += n; hn++; } }
			if (cmp) { if (mm.empty()) note("write %04x %02x not in MAME\n", a, d); else { Ev e = mm.front(); mm.pop_front(); if (e.a != a || e.d != d) { wmbad++; note("main write %ld frame %ld ours %lld %04x %02x MAME %lld %04x %02x\n", wm, fr, c, a, d, e.c, e.a, e.d); } else { hm[c - e.c]++; } } }
			wm++;
		} else if (B(w_latch)) other[B(ma)]++;
		else if (B(mwr) && !((B(ma) >= 0x6000 && B(ma) < 0x6c00) || (B(ma) >= 0x9000 && B(ma) < 0x9400) || (B(ma) >= 0x9800 && B(ma) < 0xa000))) other[B(ma) & 0xff00]++;
		if (B(iow)) {
			unsigned a = B(sa) & 255, d = B(sdo);
			if (cmp) { if (ms.empty()) note("sound write %02x %02x not in MAME\n", a, d); else { Ev e = ms.front(); ms.pop_front(); if (e.a != a || e.d != d) { wsbad++; note("sound write %ld frame %ld ours %lld %02x %02x MAME %lld %02x %02x\n", ws, fr, cyc, a, d, e.c, e.a, e.d); } else hs[cyc - e.c]++; } }
			ws++;
		}
		if (B(tempo)) { ticks++; if (!B(nmi_on) || B(s_nmi)) lost++; }
		bool pe = B(frame_go); if (pe) { vb++; if (!B(nmi_on)) vblost++; }
		if (!started || pe) {
			// the memory as MAME sees it at the end of a picture; its first call is one picture after the start
			if (started) {
				long k = fr;   // number of MAME's call
				if (cmp && k < (long)mf.size()) {
					if (mr && fread(mram.data(), 1, 7168, mr) == 7168) {
						long b = 0, st = 0;
						for (int i = 0; i < 7168; i++) { u8 q = i < 3072 ? wram[i] : i < 4096 ? vram[i - 3072] : i < 5120 ? sram[i - 4096] : i < 6144 ? cram[i - 5120] : aram[i - 6144]; if (q != mram[i]) { bool sk = (i >= 0xB00 && i < 0xC00) || (i >= 6144 + 0x340) || i == 0x18 || i == 0x19; sk ? st++ : b++; if (!sk) note("memory frame %ld %04x ours %02x MAME %02x\n", k, i, q, mram[i]); } }
						b ? rambad++ : ramok++; if (st) stk++;
					}
					if (mp && fread(mraw.data(), 1, 229376, mp) == 229376) {
						std::vector<unsigned> m(57344); for (int i = 0; i < 57344; i++) m[i] = mraw[i*4] | mraw[i*4+1] << 8 | mraw[i*4+2] << 16;
						if (num("maz", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", m);
						prevm.swap(curm); curm.swap(m); pend = true;
					}
				}
			}
			apply(started ? fr - 1 : -2);     // MAME gives an input to the program one picture later
		}
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; u8 dot = t->prom_q; tick(); clk++;
		peak = std::max<unsigned>(peak, (unsigned)B(sum));
		if (au && (acc += 48000) >= CLK) { acc -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		started = true;
		if (pe) fr++;
		if (!ce) continue;
		if (hb && !phb) hbs = clk; if (!hb && phb) hback = clk - hse; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; } if (!hsy && phs) { hsw = clk - hs0; hse = clk; }
		if (vbl && !pvb) vbs = clk; if (vsy && !pvs) { vsp = clk - vs0; vs0 = clk; vf = clk - vbs; } if (!vsy && pvs) { vsw = clk - vs0; vbe = clk; } if (!vbl && pvb && vbe) vback = clk - vbe; phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(rgb(dot)); dots++; still = B(stop); }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != 57344) { if (fr > 1) badsize++; }
			else {
				if (lg && !still) { ll hh = 1469598103934665603LL; for (auto c : img) hh = (hh ^ c) * 1099511628211LL; fprintf(lg, "%ld picture %llx\n", npic++, hh); }
				if (turn) std::reverse(img.begin(), img.end());
				long k = fr - 1;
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
	fprintf(res, "pictures %ld, %.1f s, switches %02x hard %lld, timing %s\n", fr, clk / (double)CLK, t->in_dsw, num("hard", 0), as ? "MAME" : "board");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "frame interrupts %ld (missed %ld), handler mean %lld longest %lld cycles; sound ticks %ld (missed %ld); sound peak %u of 32767\n", vb, vblost, hn ? htot / hn : 0, hmax, ticks, lost, peak);
	fprintf(res, "position h %lld v %lld: dots before, in, after line sync %lld %lld %lld; lines before, in, after picture sync %.2f %.2f %.2f\n", num("hadj", 0), num("vadj", 0), hf / 4, hsw / 4, hback / 4, vf / (double)hsp, vsw / (double)hsp, vback / (double)hsp);
	if (cmp) {
		fprintf(res, "main writes %ld of %zu, different %ld, time %s\n", wm, nmm, wmbad, spread(hm).c_str());
		fprintf(res, "sound chip writes %ld of %zu, different %ld, time %s\n", ws, nms, wsbad, spread(hs).c_str());
		fprintf(res, "memory at each picture: equal %ld, different %ld (stack or idle count different %ld)\n", ramok, rambad, stk);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots, of these unlike the picture before too %lld\n", picok, picframes, picbad, worst, dotsbad, unexp);
	}
	if (cmp) fprintf(res, "random numbers %ld, idle loop count corrected %ld, frame count different %ld\n", rnd, rfix, rbad);
	if (npause) fprintf(res, "pauses %ld\n", pdone);
	if (prs.size()) fprintf(res, "coin presses with exactly one credit %ld, other %ld\n", cok, cbad);
	if (lg) fclose(lg);
	fprintf(res, "other writes:"); for (auto &x : other) fprintf(res, " %04x:%ld", x.first, x.second); fprintf(res, "\n");
	fclose(res); fclose(dif); if (au) fclose(au); return 0;
}
