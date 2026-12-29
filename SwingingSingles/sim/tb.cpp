// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it, line length as in MAME
//   reads=0         give the inputs by script=<file> ("frame port mask 0|1", 1 = pressed) and not by the reads MAME logged
//   slow=1          game speed of the monitor.   Every picture on the monitor is compared with the newest one the game had finished; <prefix>.shown lists them
//   dsw=<hex 1122> turn=1 hadj= vadj=   shot=<n,n,..|every:n>  mpic=1 also MAME's picture  wav=1  as=<0|1> timing of MAME  follow=0 do not take MAME's interrupt cycle
//   noflip=1        keep the board's flip output off, as MAME does      set2=1 the other colours
//   pause=<seed>    random pauses; the comparison goes by the cycles and pictures of the game, so it must stay equal (use pix=0)
//   long=<picture> with pause: one of them lasts 12 s
//   hash=1          <prefix>.hash: memory, writes and sound samples summed up at each picture, to compare two runs without MAME
//   help=1|2       changes the memory of the game like HELP in mame_log.lua, for runs without MAME
//   move=<seed>     H and V Position change at random moments, about once in a picture; every sync pulse is measured
//   real=1          the script goes by the time and not by the pictures of the game, so that it runs on in a pause; "frame PAUSE 1 0|1"
//   auto=<seed>     the stick moves by itself after the script
// Results go to <prefix>.txt, the first differences to <prefix>.dif, speech and coins with their times to <prefix>.ev
#include "Vssingles_board.h"
#include "Vssingles_board___024root.h"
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
#define B(x) r->ssingles_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
struct Ev { ll c; unsigned a, d; };
static const unsigned COL[2][32] = {
	{0,0xffffff,0xff0000,0xaa0000,0,0xffffff,0xffaa00,0xaa5500,0,0xffffff,0xff0000,0xffaa00,0,0xffaa00,0xff0000,0xff5500,0,0xffff00,0xffaa00,0xaa5500,0,0xff0000,0x00ff00,0xffff00,0,0x0000ff,0xaaff00,0xffaa00,0,0xff00ff,0xaa00aa,0x550055},
	{0,0xffffff,0xff0000,0x800000,0,0xf0f0f0,0xffff00,0x404040,0,0xffffff,0xff0000,0xffff00,0,0xffff00,0xd00000,0x800000,0,0xff0000,0xffff00,0x808000,0,0xff0000,0x404040,0xd0d0d0,0,0x0000ff,0x604030,0xffff00,0,0xff00ff,0x800080,0x400040}};
static const int W = 288, H = 224, N = W * H, RAM = 2560;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0x20000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = num("as", cmp), noflip = num("noflip", 0), set2 = num("set2", 0);
	std::deque<Ev> mm; std::map<long, ll> nmi; std::multimap<long, std::pair<unsigned, unsigned>> pokes; std::vector<u8> rd; size_t rp = 0; long rdbad = 0, rdn = 0, nf = 0; FILE *mp = 0, *mr = 0;
	const ll FIRST = 133450, FR = 54272;                      // cycle of MAME's first interrupt, cycles in one of its pictures
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { char t; ll c; unsigned a, d; if (sscanf(s.c_str(), "%c %lld %x %x", &t, &c, &a, &d) != 4) continue; if (t == 'm') mm.push_back({c, a, d}); else if (t == 'N') { ll k = (c - FIRST) / FR; if (!nmi.count(k)) nmi[k] = c - FIRST - k * FR; } else if (t == 'F') nf++; else if (t == 'K') pokes.insert({c, {a, d}}); }
		if (num("reads", 1)) { std::ifstream q(o["mame"] + "/reads.bin", std::ios::binary); rd.assign(std::istreambuf_iterator<char>(q), {}); }
		if (num("pix", 1)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r");
	}
	size_t nmm = mm.size();
	struct S { std::string p; unsigned k; int v; }; std::multimap<long, S> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> v) sc.insert({fr, {n, k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto *t = new Vssingles_board; auto *r = t->rootp;
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	bool turn = num("turn", 0);
	t->as_mame = as; t->slow = num("slow", 0); t->turn = turn; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->reset = 1;
	unsigned dsw = num("dsw", 0, 16); t->in_dsw0 = dsw >> 8; t->in_dsw1 = dsw; unsigned inp = 0, ext = 0; // INPUTS: 1 coin 1, 2 coin 2; EXTRA as in MAME
	auto port = [&]() { int c = 7; for (int i = 0; i < 7; i++) if (ext & 0x40 >> i) { c = i; break; } return u8(c << 2 | (inp & 2) | (~inp & 1)); };
	t->in_port = port();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 20000; i++) tick();
	B(pdiv) = 0; B(phase) = 0; B(sdiv) = 0; B(timing__DOT__h) = 0; B(timing__DOT__v) = as ? 0 : 224; t->reset = 0;
	auto &wram = B(ram__DOT__mem); auto &vram = B(coderam__DOT__mem), &cram = B(attrram__DOT__mem);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *evf = fopen((p + ".ev").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0;
	long ndif = 0; auto note = [&](const char *fmt, auto... a) { if (ndif++ < 400) fprintf(dif, fmt, a...); };
	ll clk = 0, cyc = 0, acc = 0; const int DOT = num("dot", std::string(argv[0]).find("fast") != std::string::npos ? 2 : 4); const ll CLK = 7000000LL * DOT; const int LATE = num("late", 14);
	long wm = 0, wmbad = 0; std::map<ll, long> hm; ll last_t = 0;
	long fr = 0, ramok = 0, rambad = 0, stk = 0, picok = 0, picbad = 0, worst = 0, badsize = 0, picframes = 0; ll dotsbad = 0, unexp = 0;
	unsigned peak = 0; int vmin = 0, vmax = 0; bool busy = 0; long phrases = 0; int nm = 0;
	std::vector<unsigned> img, prevm, curm(N); std::vector<u8> mraw(N * 4), mram(RAM); std::vector<unsigned> shown;
	// FFC0 FFC1 keep a register the program saves before it ever sets it: FFFF after a reset in MAME, 0000 in the T80. Nothing reads it
	std::map<unsigned, long> other, ios;
	const int help = num("help", 0);
	unsigned rseed = num("auto", 0), rs2 = rseed; int left = 0;
	ll pauses0 = 0;
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; if (s.p == "PAUSE") { t->pause = s.v; pauses0 += s.v; continue; } unsigned &w = s.p == "INPUTS" ? inp : ext; w = s.v ? w | s.k : w & ~s.k; }
		if (rseed && k > num("from", 600)) { if (left-- <= 0) { rs2 = rs2 * 1103515245u + 12345u; ext = (ext & ~0x3c) | 4 << (rs2 >> 16 & 3); left = 10 + (rs2 >> 20) % 50; } }
		if (rd.empty()) t->in_port = port(); };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n%d %d\n255\n", H, W); for (int y = 0; y < W; y++) for (int x = 0; x < H; x++) { unsigned c = m[(H - 1 - x) * W + y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	// geometry of the output
	ll vbs = 0, vf = 0, vbe = 0, vback = 0, hback = 0, hse = 0; ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0;
	ll vpmin = 1LL << 60, vpmax = 0;
	bool rold = false, pend = false, begun = !as;
	long longp = num("long", 0);                              // from this picture on one pause of 12 s
	unsigned rs = num("pause", 0); ll ptime = 0, nextp = 2000000, pauses = 0; auto rnd = [&]() { rs = rs * 1103515245u + 12345u; return rs >> 8; };
	FILE *hsh = num("hash", 0) ? fopen((p + ".hash").c_str(), "w") : 0; unsigned hw = 0, ha = 0;
	std::map<long, std::vector<u8>> hist; std::vector<u8> gimg, simg; long gidx = 0, sidx = 0, sok = 0, sbad = 0, again = 0, skipped = 0; bool pgv = 1, sturn = 0; FILE *shf = fopen((p + ".shown").c_str(), "w");
	unsigned mvs = num("move", 0), cred = 0; ll nextm = 1000000, moves = 0; const ll FRAME = 448LL * 256 * DOT; const bool real = num("real", 0);
	ll hwmin = 1LL << 60, hwmax = 0, vwmin = 1LL << 60, vwmax = 0, hpmin = 1LL << 60, hpmax = 0, hn = 0, vn = 0, inpic = 0, atline = 0; std::set<unsigned> seen;
	while (real ? clk < frames * FRAME : fr < frames) {
		if (!begun) { // the 6845 of MAME starts to count when it has been set up
			if (cyc >= FIRST - 2) { B(timing__DOT__v) = 223; B(timing__DOT__h) = 423 - 2 * (FIRST - cyc) + 1; begun = true; } else B(timing__DOT__v) = 0;
		}
		if (mvs && clk >= nextm) { mvs = mvs * 1103515245u + 12345u; t->h_adj = mvs >> 12 & 15; t->v_adj = mvs >> 20 & 15; moves++; nextm = clk + 1 + (mvs >> 8) % (2 * FRAME); }
		if (real && clk % FRAME == 0) apply(clk / FRAME);
		if (wram[0xc7] != cred) { cred = wram[0xc7]; fprintf(evf, "%.3f s credit %02x\n", clk / (double)CLK, cred); }
		if (rs && clk >= nextp) { t->pause = !t->pause; pauses += t->pause; nextp = clk + 1 + rnd() % (t->pause ? 6000000 : 12000000); if (t->pause && longp && fr >= longp) { nextp = clk + 12 * CLK; longp = 0; } }
		if (B(stop)) ptime++;
		if (noflip) B(flip) = 0;
		if (hsh) { if (B(iow)) hw = (hw ^ (B(ma) << 8 | B(mdo))) * 16777619u; if (B(mwr)) hw = (hw ^ (B(ma) << 8 | B(mdo)) ^ 0x80000000u) * 16777619u; if (B(ce_ay)) ha = (ha ^ (unsigned short)t->audio) * 16777619u; }
		// what the processor did in the last clock
		unsigned io = B(ma) & 255;
		bool rn = B(ior_now) && (io == 0x16 || io == 0x18 || io == 0x1c);
		if (rn && !rold) {
			rdn++;
			if (!rd.empty() && rp + 1 < rd.size()) { if (rd[rp] != io && rdbad++ < 20) note("read %ld frame %ld port %02x MAME %02x\n", rdn, fr, io, rd[rp]); u8 x = rd[rp + 1]; rp += 2; (io == 0x16 ? t->in_dsw0 : io == 0x18 ? t->in_dsw1 : t->in_port) = x; }
		}
		rold = rn;
		if (B(cen_p)) cyc++;
		if (B(iow)) {
			unsigned a = io, d = B(mdo); ll c = cyc; ios[a]++;
			if (cmp) { if (mm.empty()) note("write %02x %02x not in MAME\n", a, d); else { Ev e = mm.front(); mm.pop_front(); if (e.a != a || e.d != d) { wmbad++; note("write %ld frame %ld ours %lld %02x %02x MAME %lld %02x %02x\n", wm, fr, c, a, d, e.c, e.a, e.d); } else { hm[c - e.c]++; if (c - e.c != last_t) { note("write %ld frame %ld %02x at %lld MAME %lld (%+lld)\n", wm, fr, a, c, e.c, c - e.c); last_t = c - e.c; } } } }
			wm++;
		} else if (B(mwr) && !(B(ma) >= 0xf800 || B(ma) < 0x100 || (B(ma) >= 0x800 && B(ma) < 0x900))) other[B(ma)]++;
		if (B(busy) != busy) { busy = B(busy); if (busy) { phrases++; fprintf(evf, "%.3f s frame %ld phrase %d", clk / (double)CLK, fr, B(talk) >> 1 & 3); } else fprintf(evf, " end %.3f s\n", clk / (double)CLK); }
		bool pe = B(picture_end);
		if (pe && cmp && num("follow", 1)) { auto q = nmi.find((cyc - FIRST + 100) / FR); int x = q == nmi.end() ? 0 : q->second - LATE; B(mame_late) = x < 0 ? 0 : x > 60 ? 60 : x; }
		if (pe) {
			nm++;
			// the memory as MAME sees it at the end of a picture. Its calls 0 and 1 come before the 6845 is set up
			long k = nm;
			if (cmp && nm == 1) for (int i = 0; i < 2; i++) { if (mr && fread(mram.data(), 1, RAM, mr)) {} if (mp && fread(mraw.data(), 1, N * 4, mp)) {} }
			else if (cmp && k < nf) {
				if (mr && fread(mram.data(), 1, RAM, mr) == (size_t)RAM) {
					long b = 0, st = 0;
					for (int i = 0; i < RAM; i++) { u8 q = i < 2048 ? wram[i] : i < 2304 ? vram[i - 2048] : cram[i - 2304]; if (q != mram[i] && !((i | 1) == 0x7c1 && q == 0 && mram[i] == 0xff)) { bool sk = i >= 0x680 && i < 2048; sk ? st++ : b++; if (sk && stk < 3) note("stack frame %ld %04x ours %02x MAME %02x\n", k, i + 0xf800, q, mram[i]); if (!sk) note("memory frame %ld %04x ours %02x MAME %02x\n", k, i < 2048 ? i + 0xf800 : i < 2304 ? i - 2048 : i - 2304 + 0x800, q, mram[i]); } }
					b ? rambad++ : ramok++; if (st) stk++;
				}
				if (mp && fread(mraw.data(), 1, N * 4, mp) == (size_t)N * 4) {
					std::vector<unsigned> m(N); for (int i = 0; i < N; i++) m[i] = mraw[i*4] | mraw[i*4+1] << 8 | mraw[i*4+2] << 16;
					if (num("mpic", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", m);
					prevm.swap(curm); curm.swap(m); pend = true;
				}
			}
			if (nm > 1) { auto q = pokes.equal_range(k); for (auto i = q.first; i != q.second; ++i) wram[i->second.first & 2047] = i->second.second; }
			if (help && nm > 440 && wram[2] & 1) { // the same as in mame_log.lua
				auto rb = [&](unsigned a) -> u8 & { return wram[a & 2047]; };
				if (help == 2 && rb(0xfd27) == 1) rb(0xfd27) = 2;
				if (rb(0xf92b) == 1) rb(0xf92b) = 3;
				u8 w = rb(0xf8ff);
				if (rb(0xf800) == 3 && nm % 64 == 0 && rb(0xf8d6) & 0x40 && !((rb(0xf8d3) | rb(0xf8d7)) & 0x40) && (w == 2 || w == 3 || w == 0)) {
					if (w == 3) rb(0xfd82) = 0; else if (w == 2) rb(0xf800) = 0; else rb(0xf8ff) = 5;
					rb(0xf8d3) |= 0x40; rb(0xf8d4) &= 0xbf; rb(0xf8d5) &= 0xbf;
				}
			}
			if (!real) apply(nm - 1);     // MAME gives an input to the program one picture later
		}
		if (hsh && pe) { unsigned h = 0; for (int i = 0; i < 2048; i++) h = (h ^ wram[i]) * 16777619u; for (int i = 0; i < 256; i++) h = (h ^ (vram[i] << 8 | cram[i])) * 16777619u; fprintf(hsh, "%ld %08x %08x %08x\n", fr, h, hw, ha); }
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; u8 dot = t->pen; bool ghb = B(g_hblank), gvb = B(g_vblank); u8 gdot = B(g_pen);
		bool pick = ce && B(mh) == 0 && B(mv) == 226;
		tick(); clk++;
		peak = std::max<unsigned>(peak, (unsigned)B(both)); { int s = (signed char)B(voice); vmin = std::min(vmin, s); vmax = std::max(vmax, s); }
		if (au && (acc += 48000) >= CLK) { acc -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		if (pe) fr++;
		if (!ce) continue;
		if (fr > 4) {
			if (hsy && !phs) { hn++; hpmin = std::min(hpmin, clk - hs0); hpmax = std::max(hpmax, clk - hs0); } if (!hsy && phs) { hwmin = std::min(hwmin, clk - hs0); hwmax = std::max(hwmax, clk - hs0); }
			if (vsy && !pvs) { vn++; seen.insert(B(monitor__DOT__ha) << 4 | B(monitor__DOT__va)); } if (!vsy && pvs) { vwmin = std::min(vwmin, clk - vs0); vwmax = std::max(vwmax, clk - vs0); }
			if ((hsy && !hb) || (vsy && !vbl)) inpic++;
			if (vsy != pvs && !(hsy && !phs)) atline++;
		}
		if (hb && !phb) hbs = clk; if (!hb && phb) hback = clk - hse; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; } if (!hsy && phs) { hsw = clk - hs0; hse = clk; }
		if (vbl && !pvb) vbs = clk; if (vsy && !pvs) { vsp = clk - vs0; if (fr > 4) { vpmin = std::min(vpmin, vsp); vpmax = std::max(vpmax, vsp); } vs0 = clk; vf = clk - vbs; } if (!vsy && pvs) { vsw = clk - vs0; vbe = clk; } if (!vbl && pvb && vbe) vback = clk - vbe; phs = hsy; pvs = vsy;
		if (!ghb && !gvb) { img.push_back(COL[set2][gdot]); gimg.push_back(gdot); }
		if (!hb && !vbl) { simg.push_back(dot); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if ((int)simg.size() != N) { if (fr > 2) badsize++; }
			else if (sidx > 0 && hist.count(sidx)) {
				if (sturn) std::reverse(simg.begin(), simg.end());
				long b = 0; unsigned h = 0; for (int i = 0; i < N; i++) { b += simg[i] != hist[sidx][i]; h = (h ^ simg[i]) * 16777619u; }
				if (b) { sbad++; if (sbad < 10) note("monitor: %ld dots differ from picture %ld\n", b, sidx); } else sok++;
				fprintf(shf, "%ld %08x\n", sidx, h);
				if (shots.count(sidx)) { std::vector<unsigned> m(N); for (int i = 0; i < N; i++) m[i] = COL[set2][simg[i]]; if (sturn) std::reverse(m.begin(), m.end()); ppm(p + "_s" + std::to_string(sidx) + ".ppm", m); }
			}
			simg.clear();
		}
		if (pick) { long n = gidx; if (sidx > 0) { if (n == sidx) again++; else skipped += n - sidx - 1; } sidx = n; sturn = t->turn; }
		if (gvb && !pgv) {
			gidx++; if ((int)gimg.size() == N) hist[gidx] = gimg; hist.erase(gidx - 6); gimg.clear();
			if ((int)img.size() != N) { if (fr > 2) badsize++; }
			else {
				long k = nm;
				if (shots.count(k) || (every && k % every == 0)) ppm(p + "_" + std::to_string(k) + ".ppm", img);
				// MAME hands out at call k the picture it made one before
				if (cmp && pend && (int)shown.size() == N && nm > 3) {
					long b = 0, u = 0; int fx = -1, fy = -1; for (int i = 0; i < N; i++) if (shown[i] != curm[i]) { b++; if (fx < 0) { fx = i % W; fy = i / W; } if ((int)prevm.size() != N || shown[i] != prevm[i]) u++; }
					picframes++; if (b) { picbad++; dotsbad += b; unexp += u; worst = std::max(worst, b); if (picbad <= 20) note("picture %ld: %ld dots differ, %ld also from the one before, first x %d y %d\n", k, b, u, fx, fy); } else picok++;
					pend = false;
				}
				shown = img;
			}
			img.clear();
			if (fr % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
		}
		pvb = vbl; pgv = gvb;
	}
	auto spread = [&](std::map<ll, long> &h) { ll n = 0; for (auto &x : h) n += x.second; if (!n) return std::string("none"); std::ostringstream s; s << h.begin()->first << " to " << h.rbegin()->first << " cycles"; ll in = 0; for (auto &x : h) if (std::abs(x.first) <= 40) in += x.second; s << ", " << in << " of " << n << " within 40"; return s.str(); };
	fprintf(res, "pictures %ld, %.1f s, switches %04x, timing %s\n", fr, clk / (double)CLK, dsw, as ? "MAME" : "core");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz (clocks %lld to %lld), sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vpmin, vpmax, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "sound peak %u of 2046, speech %d to %d, phrases %ld\n", peak, vmin, vmax, phrases);
	fprintf(res, "position h %lld v %lld: dots before, in, after line sync %lld %lld %lld; lines before, in, after picture sync %.2f %.2f %.2f\n", num("hadj", 0), num("vadj", 0), hf / DOT, hsw / DOT, hback / DOT, vf / (double)hsp, vsw / (double)hsp, vback / (double)hsp);
	fprintf(res, "all sync pulses: line %lld, width %.2f to %.2f dots, distance %.2f to %.2f; picture %lld, width %.3f to %.3f lines, distance %.3f to %.3f; dots of sync inside the picture %lld, picture sync edges away from a line sync %lld\n", hn, hwmin / (double)DOT, hwmax / (double)DOT, hpmin / (double)DOT, hpmax / (double)DOT, vn, vwmin / (double)hsp, vwmax / (double)hsp, vpmin / (double)hsp, vpmax / (double)hsp, inpic, atline);
	fprintf(res, "on the monitor: %ld pictures the same as the newest finished one, %ld different; %ld pictures of the game not shown, %ld shown twice\n", sok, sbad, skipped, again);
	if (mvs) fprintf(res, "position changed %lld times, %zu different ones used\n", moves, seen.size());
	if (cmp) {
		fprintf(res, "port and sound writes %ld of %zu, different %ld, time %s\n", wm, nmm, wmbad, spread(hm).c_str());
		fprintf(res, "memory at each picture: equal %ld, different %ld (stack different %ld)\n", ramok, rambad, stk);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots, of these unlike the picture before too %lld\n", picok, picframes, picbad, worst, dotsbad, unexp);
		fprintf(res, "input reads %ld of %zu, other port %ld\n", rdn, rd.size() / 2, rdbad);
	}
	fprintf(res, "writes to the ports:"); for (auto &x : ios) fprintf(res, " %02x:%ld", x.first, x.second); fprintf(res, "\n");
	fprintf(res, "other writes:"); for (auto &x : other) fprintf(res, " %04x:%ld", x.first, x.second); fprintf(res, "\n");
	if (num("pause", 0)) fprintf(res, "pauses %lld, together %.1f s\n", pauses, ptime / (double)CLK);
	if (hsh) fclose(hsh);
	fclose(shf); fclose(res); fclose(dif); fclose(evf); if (au) fclose(au); return 0;
}
