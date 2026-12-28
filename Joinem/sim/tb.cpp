// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix game=<0-3> [key=value ...]
//   mame=<folder>   compare with it, interrupts and sound clocks as in MAME
//   script=<file>   "frame port mask 0|1", the same file as for MAME
//   joy=<file>      "millisecond player mask 0|1" through controls.sv (bits: right left down up b1-b4 start1 start2 coin1 coin2)
//   dsw=<hex, both switches> turn=1 hadj= vadj=   shot=<n,n,..|every:n>  wav=1  as=<0|1> clocks of MAME  watch=<hex address in the RAM image>,...
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vtop.h"
#include "Vtop___024root.h"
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
#define B(x) r->top__DOT__board__DOT__##x
typedef unsigned char u8; typedef long long ll;
struct Ev { ll c; unsigned a, d; };
// the colour MAME gives to a byte of the PROMs or of the colour RAM
static unsigned mcol(unsigned v, bool jack) {
	unsigned r = v & 7, g = v >> 3 & 7, b = v >> 6;
	if (jack) { auto p3 = [](unsigned x) { return x << 5 | x << 2 | x >> 1; }; return p3(r) << 16 | p3(g) << 8 | b * 0x55; }
	auto w = [](unsigned x) { return (x & 1) * 0x21 + (x >> 1 & 1) * 0x47 + (x >> 2 & 1) * 0x97; }; return w(r) << 16 | w(g) << 8 | ((b & 1) * 0x52 + (b >> 1) * 0xAD);
}
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	int game = num("game", 0); bool jack = game == 3; const int H = game == 1 ? 240 : 224, N = H * 256, TOP = game == 1 ? 8 : 16;
	const int R0 = jack ? 0x2000 : 0x1800, R1 = jack ? 0 : 0x100, RS = R0 + R1 + 0x800, RN = RS + 0x400;
	std::vector<u8> rom(0x68000); FILE *f = fopen(argv[1], "rb"); if (!f || !fread(rom.data(), 1, rom.size(), f)) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = num("as", cmp);
	// the drivers of Joinem and Uncle Poo ask for the timer again and again, how often is chance
	auto poll = [&](unsigned a, unsigned d) { return game < 2 && (a & 0xffff) < 0x100 && (a & 0xff) == 0x80 && d == 0x0f; };
	std::deque<Ev> mm, ms; std::deque<ll> ii[3];     // ii: MAME's interrupts, normal, frame, sound
	std::vector<ll> mi[3]; const bool force = num("irqs", 0);
	 std::vector<ll> mf; FILE *mp = 0, *mr = 0;
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { char t; ll c; unsigned a, d; if (sscanf(s.c_str(), "%c %lld %x %x", &t, &c, &a, &d) != 4) continue; if (t == 'm') mm.push_back({c, a, d}); else if (t == 's') { if (!poll(a, d)) ms.push_back({c, a, d}); } else if (t == 'i' || t == 'n' || t == 'j') { ii[t == 'i' ? 0 : t == 'n' ? 1 : 2].push_back(c); } else mf.push_back(c); }
		for (int i = 0; i < 3; i++) mi[i].assign(ii[i].begin(), ii[i].end());
		if (num("pix", 1)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r");
	}
	size_t nmm = mm.size(), nms = ms.size();
	struct S { std::string p; unsigned k; int v; }; std::multimap<long, S> sc, js;
	auto load = [&](const char *k, auto &to) { if (!o.count(k)) return; std::ifstream s(o[k]); if (!s) exit(2); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned m; int v; if (q >> fr >> n >> std::hex >> m >> v) to.insert({fr, {n, m, v}}); } };
	load("script", sc); load("joy", js);
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	std::vector<unsigned> watch; { std::string s; std::istringstream q(o["watch"]); while (std::getline(q, s, ',')) watch.push_back(strtoul(s.c_str(), 0, 16)); }
	auto *t = new Vtop; auto *r = t->rootp;
	auto *t2 = new Vtop; auto *q = t2->rootp; const bool sort = num("sort", 0);     // a second board that only shows pictures
	auto tick2 = [&]() { bool c = t2->cpu_step; t2->clk = 0; t2->cpu_clk = 0; t2->eval(); t2->clk = 1; t2->cpu_clk = c; t2->eval(); };
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	t->irq_ext = force; t->no_filter = num("nofilter", 0); t->real_timer = num("fixtimer", 0);
	bool turn = num("turn", 0); const bool pausing = num("pausing", 0); long pwait = 1000000, pauses = 0, coinp = 0; const ll jump = num("jump", 0); ll jwait = 1000000, jumps = 0, early = 0, dotsseen = 0; unsigned long long osig = 0;
	t->as_mame = as; t->game = game; t->turn = turn; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->reset = 1;
	unsigned dsw = num("dsw", 0, 16); t->dsw1 = dsw >> 8; t->dsw2 = dsw; t->joy1 = t->joy2 = 0; t->raw = !o.count("joy");
	u8 in[3] = {0, 0, (u8)(jack ? 0 : 0x40)}; auto ports = [&] { t->raw0 = in[0]; t->raw1 = in[1]; t->raw2 = in[2]; }; ports();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 9000; i++) tick();
	if (sort) {
		t2->as_mame = 1; t2->game = game; t2->turn = turn; t2->irq_ext = 1; t2->pause = 1; t2->raw = 1; t2->raw2 = 0x40; t2->dsw1 = t->dsw1; t2->dsw2 = t->dsw2; t2->reset = 1;
		for (size_t i = 0; i < 0x18000; i++) { t2->rom_wr = 1; t2->rom_addr = i; t2->rom_data = rom[i]; tick2(); } t2->rom_wr = 0; for (int i = 0; i < 9000; i++) tick2();
		t2->reset = 0; for (int i = 0; i < 700000; i++) tick2();
		if (!q->top__DOT__board__DOT__stopped) return 3;
	}
	// MAME starts at the end of a picture
	B(timing__DOT__h) = 0; B(timing__DOT__v) = TOP + H; B(pdiv) = 0; B(cdiv) = 0; B(sound__DOT__cyc) = num("tofs", -3) & 0x1fff; { unsigned q = (10240 + num("tofs", -3)) % 10240; B(sound__DOT__div) = q & 1023; B(sound__DOT__five) = q / 1024 % 5; B(sound__DOT__two) = q / 5120; } t->reset = 0;
	auto &wram = B(ram__DOT__mem); auto &spr = B(sprites__DOT__mem); auto &vram = B(charram__DOT__mem); auto &cram = B(colourram__DOT__mem); auto &aram = B(sound__DOT__ram__DOT__mem);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0;
	if (!res || !dif) return 2;
	const bool mainonly = num("mainonly", 0);     // no notes about the sound half
	long ndif = 0; auto note = [&](const char *fmt, auto... a) { if (mainonly && !strncmp(fmt, "sound", 5)) return; if (ndif++ < 400) fprintf(dif, fmt, a...); };
	ll clk = 0, cyc = 0, acc = 0; const ll CLK = 18000000;
	long wm = 0, ws = 0, wmbad = 0, wsbad = 0; std::map<ll, long> hm, hs;
	struct Snap { long k; u8 vram[1024], cram[1024], spr[256], pal[32], control, flip; }; std::deque<Snap> snaps;
	long ramlast = 0, palw = 0, cause[4] = {0, 0, 0, 0}, beam = 0; std::map<ll, long> hi[3];
	// the picture our video half makes of memory that nobody touches while it is drawn
	const bool rgbout = num("rgb", 0);     // compare the colours as they leave the core
	auto still = [&](const Snap &s) {
#define Q(x) q->top__DOT__board__DOT__##x
		for (int i = 0; i < 1024; i++) { Q(charram__DOT__mem)[i] = s.vram[i]; Q(colourram__DOT__mem)[i] = s.cram[i]; } for (int i = 0; i < 256; i++) Q(sprites__DOT__mem)[i] = s.spr[i]; for (int i = 0; i < 32; i++) Q(pal)[i] = s.pal[i];
		Q(control) = s.control; Q(flip) = s.flip; std::vector<unsigned> m; int n = 0; bool ov = t2->vblank;
		while (n < 3) { bool ce = t2->ce_pix, hb = t2->hblank, vb = t2->vblank; unsigned c = Q(colour), out = t2->rgb; tick2(); if (!ce) continue; if (n == 2 && !hb && !vb) m.push_back(rgbout ? out : mcol(c, jack)); if (vb && !ov) n++; ov = vb; }
		if (turn) std::reverse(m.begin(), m.end()); return m; };
	unsigned long long mark = 1469598103934665603ull; auto stamp = [&](ll x) { mark = (mark ^ (unsigned long long)x) * 1099511628211ull; };     // of every write with its time and of the memory at each picture
	long fr = 0, ramok = 0, rambad = 0, stk = 0, picok = 0, picbad = 0, worst = 0, badsize = 0, picframes = 0; ll dotsbad = 0, unexp = 0;
	long irqs = 0, irqlost = 0, nmis = 0, sticks = 0, waits = 0, cmds = 0, cmdlost = 0, filters = 0, flips = 0; unsigned peak = 0; bool otwo = 0, oirq = 0, oflip = 0;
	std::vector<unsigned> img, prevm, curm(N), shown; std::vector<u8> mraw(N * 4), mram(RN), old(watch.size());
	auto ourram = [&](int i) -> u8 { if (i < R0) return wram[i]; i -= R0; if (i < R1) return spr[i]; i -= R1; if (i < 0x400) return vram[i]; if (i < 0x800) return cram[i - 0x400]; return aram[i - 0x800]; };
	auto stackp = [&](int i) { if (i >= RS) return i >= RS + 0x380; return jack ? i >= 0xb80 && i < 0xc00 : game == 1 ? i >= 0x1780 && i < 0x1800 : i >= 0xf80 && i < 0x1000; };
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; if (s.p == "POKE") continue; u8 &w = in[s.p[2] - '0']; w = s.v ? w | s.k : w & ~s.k; } ports(); };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n%d 256\n255\n", H); for (int y = 0; y < 256; y++) for (int x = 0; x < H; x++) { unsigned c = jack ? m[x * 256 + 255 - y] : m[(H - 1 - x) * 256 + y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0, hmin = 1 << 30, hmax = 0, vmin = 1 << 30, vmax = 0, wmin = 1 << 30, wmax = 0, xmin = 1 << 30, xmax = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0, nh = 0, nv = 0;
	std::vector<std::pair<unsigned, u8>> pokes; bool started = false, pend = false; ll nextms = 0;
	while (fr < frames) {
		if (force && B(cen_p)) {
			static const ll K[3] = {num("ki", 12), num("kn", 11), num("kj", 12)}; static ll off = -1; ll now = cyc + 1;
			for (int i = 0; i < 3; i++) while (!ii[i].empty() && now >= ii[i].front() - K[i]) { ii[i].pop_front(); if (i == 0) B(irq) = 1; else if (i == 1) { B(nmi) = 1; off = now + 8; } else B(sound__DOT__irq) = 1; }
			if (off >= 0 && now >= off) { B(nmi) = 0; off = -1; }
		}
		if (cmp) { static bool o[3]; static size_t at[3]; bool m = !B(m1_n), sm = !B(sound__DOT__m1_n); bool w[3] = {m && B(ma) == 0x38, m && B(ma) == 0x66, sm && B(sound__DOT__a) == 0x38};
			for (int i = 0; i < 3; i++) { if (w[i] && !o[i] && at[i] < mi[i].size()) { ll q = cyc - mi[i][at[i]++]; hi[i][q]++; if (i == 2 && dif) fprintf(dif, "command taken at %lld, %lld after MAME\n", cyc, q); } o[i] = w[i]; } }
		if (B(cen_p)) { cyc++; if (!B(wait_n)) waits++; }
		if (B(mwr) && (B(sel_snd) || B(sel_ctl) || B(sel_pal))) {
			unsigned a = B(ma), d = B(mdo); stamp(cyc); stamp(a << 8 | d); if (B(sel_pal)) palw++; if (a == 0xb400) { cmds++; if (B(sound__DOT__irq)) cmdlost++; }
			if (cmp) { if (mm.empty()) note("write %04x %02x not in MAME\n", a, d); else { Ev e = mm.front(); mm.pop_front(); if (e.a != a || e.d != d) { wmbad++; note("main write %ld frame %ld ours %lld %04x %02x MAME %lld %04x %02x\n", wm, fr, cyc, a, d, e.c, e.a, e.d); } else hm[cyc - e.c]++; } }
			wm++;
		}
		if (B(sound__DOT__w_addr) || B(sound__DOT__w_data) || B(sound__DOT__w_filter)) {
			unsigned a = B(sound__DOT__a), d = B(sound__DOT__dout); if (B(sound__DOT__w_filter)) filters++; else a &= 0xff; stamp(cyc); stamp(a << 8 | d);
			if (poll(a, d)) ; else if (cmp) { if (ms.empty()) note("sound write %02x %02x not in MAME\n", a, d); else { Ev e = ms.front(); ms.pop_front(); e.a = e.a >= 0x6000 ? e.a : e.a & 0xff; if (e.a != a || e.d != d) { wsbad++; note("sound write %ld frame %ld ours %lld %04x %02x MAME %lld %04x %02x\n", ws, fr, cyc, a, d, e.c, e.a, e.d); } else hs[cyc - e.c]++; } }
			if (!poll(a, d)) ws++;
		}
		if (B(irq) && !oirq) irqs++; oirq = B(irq);
		if (B(sound__DOT__two) && !otwo) sticks++; otwo = B(sound__DOT__two);
		if (B(flip) != oflip) flips++; oflip = B(flip);
		bool pe = B(picture_end) && !B(stopped); if (pe && B(control) & 0x20) nmis++;
		if (!started || pe) {
			if (started) {
				if (sort) { Snap s; s.k = fr; for (int i = 0; i < 1024; i++) { s.vram[i] = vram[i]; s.cram[i] = cram[i]; } for (int i = 0; i < 256; i++) s.spr[i] = spr[i]; for (int i = 0; i < 32; i++) s.pal[i] = B(pal)[i]; s.control = B(control); s.flip = B(flip); snaps.push_front(s); if (snaps.size() > 3) snaps.pop_back(); }
				{ auto q = sc.equal_range(fr); for (auto i = q.first; i != q.second; ++i) if (i->second.p == "POKE") pokes.push_back({i->second.k, (u8)i->second.v}); }
				long k = fr; for (int i = 0; i < RN; i++) stamp(ourram(i));
				for (size_t i = 0; i < watch.size(); i++) { u8 q = ourram(watch[i]); if (q != old[i]) fprintf(dif, "watch frame %ld %04x %02x\n", k, watch[i], q); old[i] = q; }
				if (cmp && k < (long)mf.size()) {
					if (mr && fread(mram.data(), 1, RN, mr) == (size_t)RN) {
						long b = 0, st = 0;
						for (int i = 0; i < RN; i++) { u8 q = ourram(i); if (q != mram[i] && !(mainonly && i >= RS)) { bool sk = stackp(i); sk ? st++ : b++; if (!sk) note("memory frame %ld %04x ours %02x MAME %02x\n", k, i, q, mram[i]); } }
						b ? rambad++ : ramok++; ramlast = b; if (st) stk++;
					}
					if (mp && fread(mraw.data(), 1, N * 4, mp) == (size_t)N * 4) {
						std::vector<unsigned> m(N); for (int i = 0; i < N; i++) m[i] = mraw[i*4] | mraw[i*4+1] << 8 | mraw[i*4+2] << 16;
						if (num("maz", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", m);
						prevm.swap(curm); curm.swap(m); pend = true;
					}
				}
			}
			for (auto &x : pokes) wram[x.first - (jack ? 0x4000 : 0x8000)] = x.second; pokes.clear();
			apply(started ? fr - 1 : -2);     // MAME gives an input to the program one picture later
		}
		if (!t->raw && clk >= nextms * (CLK / 1000)) { auto q = js.equal_range(nextms); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; unsigned w = s.p == "2" ? t->joy2 : t->joy1; w = s.v ? w | s.k : w & ~s.k; if (s.p == "2") t->joy2 = w; else t->joy1 = w; } nextms++; }
		if (jump && !--jwait) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; jumps++; jwait = 1 + rand() % (2 * jump); }     // position changed at any moment
		if (pausing && !--pwait) { t->pause = !t->pause; pauses += t->pause; coinp += t->pause && (t->raw ? in[2] & 3 : (t->joy1 | t->joy2) & 0xc00); pwait = 1 + rand() % (t->pause ? 900000 : 9000000); }     // random moments
		{ unsigned long long sig = (unsigned long long)t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync; if (t->ce_pix && clk > 100) { dotsseen++; early += sig != osig; } osig = sig; }     // the picture one clock before the edge and at it
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; unsigned c8 = B(colour), real = t->rgb; tick(); clk++;
		if (au && (acc += 48000) >= CLK) { acc -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		peak = std::max<unsigned>(peak, (unsigned)(short)t->audio);
		started = true;
		if (pe) fr++;
		if (!ce) continue;
		if (hb && !phb) hbs = clk; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; if (nh++ > 2) { hmin = std::min(hmin, hsp); hmax = std::max(hmax, hsp); } } if (!hsy && phs) { hsw = clk - hs0; if (nh > 2) { wmin = std::min(wmin, hsw); wmax = std::max(wmax, hsw); } }
		if (vsy && !pvs) { vsp = clk - vs0; vs0 = clk; if (nv++ > 1) { vmin = std::min(vmin, vsp); vmax = std::max(vmax, vsp); } } if (!vsy && pvs) { vsw = clk - vs0; if (nv > 1) { xmin = std::min(xmin, vsw); xmax = std::max(xmax, vsw); } } phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(cmp && !rgbout ? mcol(c8, jack) : real); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if ((int)img.size() != N) { if (fr > 1) badsize++; }
			else {
				if (turn) std::reverse(img.begin(), img.end());
				long k = fr - 1;
				if (shots.count(k) || (every && k % every == 0)) ppm(p + "_" + std::to_string(k) + ".ppm", img);
				// MAME hands out at call k the picture it made one before
				if (cmp && pend && (int)shown.size() == N) {
					long b = 0, u = 0; int fx = -1, fy = -1; for (int i = 0; i < N; i++) if (shown[i] != curm[i]) { b++; if (fx < 0) { fx = i & 255; fy = i >> 8; } if ((int)prevm.size() != N || shown[i] != prevm[i]) u++; }
					picframes++; if (b) { picbad++; dotsbad += b; unexp += u; worst = std::max(worst, b); note("picture %ld: %ld dots differ, %ld also from the one before, first x %d y %d\n", k, b, u, fx, fy + TOP);
						if (sort) { int c = 3; long at = -1; if (!jack || palw >= 32) for (auto &s : snaps) if (still(s) == curm) { c = 0; at = s.k; break; } if (c && jack && palw < 32) c = 1; else if (c && ramlast) c = 2; cause[c]++; fprintf(dif, "cause %ld: %s (picture of memory %ld)\n", k, c == 0 ? "drawing" : c == 1 ? "no colours yet" : c == 2 ? "memory" : "UNKNOWN", at); if (c == 3) { ppm(p + "_u" + std::to_string(k) + ".ppm", img); ppm(p + "_um" + std::to_string(k) + ".ppm", curm); } } } else picok++;
					pend = false;
				}
				shown = img;
			}
			img.clear();
		}
		pvb = vbl;
	}
	auto spread = [&](std::map<ll, long> &h) { ll n = 0; for (auto &x : h) n += x.second; if (!n) return std::string("none"); std::ostringstream s; s << h.begin()->first << " to " << h.rbegin()->first << " cycles"; ll in = 0; for (auto &x : h) if (std::abs(x.first) <= 40) in += x.second; s << ", " << in << " of " << n << " within 40"; return s.str(); };
	double sec = clk / (double)CLK;
	fprintf(res, "pictures %ld, %.1f s, game %d, switches %04x, clocks %s\n", fr, sec, game, dsw, as ? "MAME" : "board");
	fprintf(res, "line %.4f kHz (%lld-%lld clocks), sync %.2f us (%lld-%lld), starts %.2f us after the picture; picture rate %.4f Hz (%lld-%lld), sync %.2f lines (%lld-%lld); visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hmin, hmax, hsw * 1e6 / CLK, wmin, wmax, hf * 1e6 / CLK, (double)CLK / vsp, vmin, vmax, vsw / (double)hsp, xmin, xmax, maxd, lastlines, badsize);
	fprintf(res, "interrupts %ld (%.1f Hz), frame interrupts %ld, waits %ld cycles (%.2f%%); commands %ld (overwritten %ld); timer %.1f Hz; filter writes %ld; flips %ld; sound peak %u\n", irqs, irqs / sec, nmis, waits, 100. * waits / cyc, cmds, cmdlost, sticks / sec, filters, flips, peak);
	fprintf(res, "position changes %lld; dots %lld, picture or sync at the ce_pix edge unlike the clock before it %lld\n", jumps, dotsseen, early);
	fprintf(res, "pauses %ld, with a coin button down %ld; mark of all writes with their time and of the memory %016llx\n", pauses, coinp, mark);
	if (cmp) {
		fprintf(res, "main writes %ld of %zu, different %ld, time %s\n", wm, nmm, wmbad, spread(hm).c_str());
		fprintf(res, "sound chip writes %ld of %zu, different %ld, time %s\n", ws, nms, wsbad, spread(hs).c_str());
		fprintf(res, "memory at each picture: equal %ld, different %ld (stack different %ld)\n", ramok, rambad, stk);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots, of these unlike the picture before too %lld\n", picok, picframes, picbad, worst, dotsbad, unexp);
	}
	if (sort) fprintf(res, "unequal pictures by cause: memory changed while the beam drew it %ld, no colours set yet %ld, memory different %ld, unknown %ld\n", cause[0], cause[1], cause[2], cause[3]);
	if (cmp) { const char *n[3] = {"interrupt", "frame interrupt", "sound interrupt"}; for (int i = 0; i < 3; i++) { fprintf(res, "%s, ours after MAME:", n[i]); int c = 0; for (auto &x : hi[i]) if (c++ < 12) fprintf(res, " %lld (%ld)", x.first, x.second); fprintf(res, " of %zu\n", mi[i].size()); } }
	fclose(res); fclose(dif); if (au) fclose(au); return 0;
}
