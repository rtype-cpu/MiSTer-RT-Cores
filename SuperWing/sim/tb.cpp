// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it, frame and tempo as in MAME
//   reads=0         give the inputs by script=<file> ("frame port mask 0|1", 1 = pressed) and not by the reads MAME logged
//   script=<file>   also "frame POKE address value" (hex, decimal): writes into the RAM of the game, in MAME too
//   dsw=<hex 1122> turn=1 hadj= vadj=   shot=<n,n,..|every:n>  wav=1  as=<0|1> timing of MAME  follow=0 do not take MAME's interrupt cycle
//   hopper=1        the core's own imitation of the coin hopper
//   pause=<seed>    random pauses; the comparison goes by the cycles and pictures of the game, so it must stay equal (use pix=0)
//   hash=1          <prefix>.hash: memory, writes and sound samples summed up at each picture, to compare two runs without MAME
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vsuperwng_board.h"
#include "Vsuperwng_board___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <ctime>
#include <deque>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->superwng_board__DOT__##x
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
	std::vector<u8> rom(0x12040); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = num("as", cmp);
	auto *t = new Vsuperwng_board; auto *r = t->rootp; t->eval();
	std::deque<Ev> mm, ms; std::map<ll, int> late; std::vector<char> tick_on; size_t tick_n = 0; bool tick_past = false; long tick_other = 0; std::vector<u8> rd; size_t rp = 0; long rdbad = 0, rdn = 0; std::vector<ll> mf; FILE *mp = 0, *mr = 0;
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { char t; ll c; unsigned a, d; if (sscanf(s.c_str(), "%c %lld %x %x", &t, &c, &a, &d) != 4) continue; if (t == 'm') mm.push_back({c, a, d}); else if (t == 's') ms.push_back({c, a, d}); else mf.push_back(c); }
		for (auto &e : mm) if (e.a == 0xa181 && e.d == 0 && e.c > 1000) { ll o = e.c % 51200; if (o < 80 && !late.count(e.c / 51200)) late[e.c / 51200] = o; }
		// MAME's sound tick k comes at cycle 12800 k and is lost when the last write to A181 was 0
		{ bool on = false; size_t i = 0; std::vector<Ev> w; for (auto &e : mm) if (e.a == 0xa181) w.push_back(e); for (ll k = 1; k <= frames * 4 + 4; k++) { while (i < w.size() && w[i].c + 1 < k * 12800) on = w[i++].d & 1; tick_on.push_back(on); } }
		if (num("reads", 1)) { std::ifstream q(o["mame"] + "/reads.bin", std::ios::binary); rd.assign(std::istreambuf_iterator<char>(q), {}); }
		if (num("pix", B(DOTS) > 2)) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r");
	}
	size_t nmm = mm.size(), nms = ms.size();
	struct S { std::string p; unsigned k; int v; }; std::multimap<long, S> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> v) sc.insert({fr, {n, k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto tick = [&]() { bool c = t->cpu_step, k = t->snd_step; t->clk = 0; t->cpu_clk = 0; t->snd_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->snd_clk = k; t->eval(); };
	bool turn = num("turn", 0);
	t->as_mame = as; t->turn = turn; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->has_hopper = num("hopper", 0); t->reset = 1;
	unsigned dsw = num("dsw", 0x8007, 16); u8 p1 = 0xff, p2 = 0xff; t->in_dsw1 = dsw >> 8; t->in_dsw2 = dsw; t->in_p1 = p1; t->in_p2 = p2;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 20000; i++) tick(); clock_t t0 = clock();
	// MAME starts at the end of a picture
	B(timing__DOT__h) = 0; B(timing__DOT__v) = 240; B(timing__DOT__extra) = 0; B(mcnt) = 0; B(pdiv) = 0; B(phase) = 0; t->reset = 0;
	auto &wram = B(ram__DOT__mem); auto &vram = B(coderam__DOT__mem), &cram = B(attrram__DOT__mem); auto &xram = B(wram__DOT__mem); auto &aram = B(sound_ram__DOT__mem);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0;
	long ndif = 0; auto note = [&](const char *fmt, auto... a) { if (ndif++ < 400) fprintf(dif, fmt, a...); };
	ll clk = 0, cyc = 0, acc = 0; const ll CLK = B(DOTS) * 6144000ll; const int LATE = num("late", 35);
	long wm = 0, ws = 0, wmbad = 0, wsbad = 0; ll tm = 0, ts = 0; std::map<ll, long> hm, hs;
	long fr = 0, ramok = 0, rambad = 0, stk = 0, picok = 0, picbad = 0, worst = 0, mem_ok = 0, badsize = 0, picframes = 0; ll dotsbad = 0, unexp = 0;
	long ticks = 0, lost = 0, vb = 0, vblost = 0; ll nmi0 = 0, hmax = 0, htot = 0, hn = 0; unsigned peak = 0;
	std::vector<unsigned> img, prevm, curm(57344); std::vector<u8> mraw(229376), mram(9728); std::vector<unsigned> shown;
	std::map<unsigned, long> other, ios;
	auto pokes = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) if (i->second.p == "POKE") B(ram__DOT__mem)[i->second.k & 0xfff] = i->second.v; };
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; if (s.p == "POKE") continue; u8 &w = s.p == "P1" ? p1 : p2; w = s.v ? w & ~s.k : w | s.k; } if (rd.empty()) { t->in_p1 = p1; t->in_p2 = p2; } };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { unsigned c = m[(223 - x) * 256 + y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	// geometry of the output
	ll vbs = 0, vf = 0, vbe = 0, vback = 0, hback = 0, hse = 0; ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0;
	bool rold = false; unsigned after_edge = 0; bool edge_seen = false; ll edges = 0, edgebad = 0;   // colour, blanking and sync right after an edge of ce_pix and right before the next
	bool started = false; bool pend = false;
	const bool follow = num("follow", 1);
	unsigned rs = num("pause", 0); ll ptime = 0, nextp = 100000, pauses = 0; auto rnd = [&]() { rs = rs * 1103515245u + 12345u; return rs >> 8; };
	FILE *hsh = num("hash", 0) ? fopen((p + ".hash").c_str(), "w") : 0; unsigned hw = 0, ha = 0;
	auto cell = [&](int i) -> u8 { return i < 4096 ? wram[i] : i < 6144 ? vram[i - 4096] : i < 8192 ? cram[i - 6144] : i < 8704 ? xram[i - 8192] : aram[i - 8704]; };
	std::vector<std::pair<int, u8>> wait_; ll wait_at = 0; long wait_k = 0, ramlate = 0;
	while (fr < frames) {
		if (!wait_.empty() && cyc >= wait_at) {
			long b = 0, st = 0; for (auto &x : wait_) if (cell(x.first) != x.second) { int i = x.first; bool sk = (i >= 0xF90 && i < 0xFF0) || i >= 8704 + 0x3C0; sk ? st++ : b++; if (!sk) note("memory frame %ld %04x ours %02x MAME %02x\n", wait_k, i < 8192 ? i + 0x7000 : i < 8704 ? i - 8192 + 0x9800 : i - 8704 + 0x2000, cell(i), x.second); }
			b ? rambad++ : st ? stk++ : ramlate++; wait_.clear();
		}
		if (rs && clk >= nextp) { t->pause = !t->pause; pauses += t->pause; nextp = clk + 1 + rnd() % (t->pause ? 6000000 : 12000000); }
		if (B(stop)) ptime++;
		if (hsh) { if (B(w_io)) hw = (hw ^ (B(ma) << 8 | B(mdo))) * 16777619u; if (B(swr)) hw = (hw ^ (B(sa) << 8 | B(sdo)) ^ 0x80000000u) * 16777619u; if (B(sen_p)) ha = (ha ^ B(both)) * 16777619u; }
		// what the processors did in the last clock
		bool rn = B(mrd_now) && B(sel_io);
		if (rn && !rold && !rd.empty()) {                 // n-th read: the value of MAME's n-th read
			unsigned w = B(ma) >> 7 & 3; rdn++;
			if (rp + 1 < rd.size()) { if (rd[rp] != w && rdbad++ < 20) note("read %ld frame %ld port %u MAME %u\n", rdn, fr, w, rd[rp]); u8 x = rd[rp + 1]; rp += 2; (w == 0 ? t->in_p1 : w == 1 ? t->in_p2 : w == 2 ? t->in_dsw1 : t->in_dsw2) = x; }
		}
		rold = rn;
		if (B(cen_p)) cyc++;
		if (B(w_io)) {
			unsigned a = B(ma), d = B(mdo); ll c = cyc; ios[a]++;
			if (a == 0xa181) { if (!(d & 1)) nmi0 = c; else if (nmi0) { ll n = c - nmi0; hmax = std::max(hmax, n); htot += n; hn++; } }
			if (cmp) { if (mm.empty()) note("write %04x %02x not in MAME\n", a, d); else { Ev e = mm.front(); mm.pop_front(); if (e.a != a || e.d != d) { wmbad++; note("main write %ld frame %ld ours %lld %04x %02x MAME %lld %04x %02x\n", wm, fr, c, a, d, e.c, e.a, e.d); } else { hm[c - e.c]++; if (std::abs(c - e.c - 5) > 1) note("main write %ld frame %ld %04x at %lld MAME %lld\n", wm, fr, a, c, e.c); } } }
			wm++;
		} else if (B(mwr) && !((B(ma) >= 0x7000 && B(ma) < 0x9000) || (B(ma) >= 0x9800 && B(ma) < 0x9a00))) other[B(ma) & 0xff00]++;
		if (B(swr) && B(sa) >= 0x3000) {
			unsigned a = B(sa), d = B(sdo);
			if (cmp) { if (ms.empty()) note("sound write %04x %02x not in MAME\n", a, d); else { Ev e = ms.front(); ms.pop_front(); if (e.a != a || e.d != d) { wsbad++; note("sound write %ld frame %ld ours %lld %04x %02x MAME %lld %04x %02x\n", ws, fr, cyc, a, d, e.c, e.a, e.d); } else hs[cyc - e.c]++; } }
			ws++;
		}
		if (B(tempo)) { ticks++; if (!B(tempo_on) || B(s_nmi)) lost++; if (cmp && B(tempo_on) != B(nmi_on)) tick_other++; tick_past = true; }
		else { if (tick_past) { tick_n++; tick_past = false; } if (cmp && follow) B(mame_tick) = tick_n < tick_on.size() ? tick_on[tick_n] : 2; }
		bool pe = B(picture_end);
		if (pe && cmp && num("follow", 1)) { auto q = late.find((cyc + 1000) / 51200); int x = q == late.end() ? 0 : q->second - LATE; B(mame_late) = x < 0 ? 0 : x; } if (pe) { vb++; if (!B(nmi_on)) vblost++; }
		if (!started || pe) {
			// the memory as MAME sees it at the end of a picture; its first call is one picture after the start
			if (started) {
				long k = fr;   // number of MAME's call
				if (cmp && k < (long)mf.size()) {
					if (mr && fread(mram.data(), 1, 9728, mr) == 9728) {
						// a byte that is just being written at this moment may come up to 60 cycles later here
						for (int i = 0; i < 9728; i++) if (cell(i) != mram[i]) wait_.push_back({i, mram[i]});
						if (wait_.empty()) ramok++; else { wait_at = cyc + 60; wait_k = k; }
					}
					if (mp && fread(mraw.data(), 1, 229376, mp) == 229376) {
						std::vector<unsigned> m(57344); for (int i = 0; i < 57344; i++) m[i] = mraw[i*4] | mraw[i*4+1] << 8 | mraw[i*4+2] << 16;
						if (num("mpic", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", m);
						prevm.swap(curm); curm.swap(m); pend = true;
					}
				}
			}
			if (started) pokes(fr);
			apply(started ? fr - 1 : -2);     // MAME gives an input to the program one picture later
		}
		if (hsh && (pe && started)) { unsigned hm = 0; for (int i = 0; i < 4096; i++) hm = (hm ^ wram[i]) * 16777619u; for (int i = 0; i < 2048; i++) hm = (hm ^ (vram[i] << 8 | cram[i])) * 16777619u; fprintf(hsh, "%ld %08x %08x %08x stage %d player %d/%d balls %d credits %d%d score", fr, hm, hw, ha, wram[0x806], wram[0x86a], wram[0x86b], wram[0x854], wram[0xf81], wram[0xf80]); for (int i = 0; i < 8; i++) fprintf(hsh, " %x", wram[0x820 + i]); fprintf(hsh, "\n"); }
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; u8 dot = t->prom_q; tick(); clk++;
		{ unsigned a = dot | hb << 8 | vbl << 9 | hsy << 10 | vsy << 11, z = t->prom_q | t->hblank << 8 | t->vblank << 9 | t->hsync << 10 | t->vsync << 11; if (ce) { edges++; if (edge_seen && a != after_edge) edgebad++; after_edge = z; edge_seen = true; } }
		peak = std::max<unsigned>(peak, (unsigned)B(both));
		if (au && (acc += 48000) >= CLK) { acc -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		started = true;
		if (pe) fr++;
		if (!ce) continue;
		if (hb && !phb) hbs = clk; if (!hb && phb) hback = clk - hse; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; } if (!hsy && phs) { hsw = clk - hs0; hse = clk; }
		if (vbl && !pvb) vbs = clk; if (vsy && !pvs) { vsp = clk - vs0; vs0 = clk; vf = clk - vbs; } if (!vsy && pvs) { vsw = clk - vs0; vbe = clk; } if (!vbl && pvb && vbe) vback = clk - vbe; phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(rgb(dot)); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != 57344) { if (fr > 1) badsize++; }
			else {
				if (turn) std::reverse(img.begin(), img.end());
				long k = fr - 1;
				if (shots.count(k) || (every && k % every == 0)) ppm(p + "_" + std::to_string(k) + ".ppm", img);
				// MAME hands out at call k the picture it made one before
				if (cmp && pend && shown.size() == 57344) {
					long b = 0, u = 0; int fx = -1, fy = -1; for (int i = 0; i < 57344; i++) if (shown[i] != curm[i]) { b++; if (fx < 0) { fx = i & 255; fy = i >> 8; } if (prevm.size() != 57344 || shown[i] != prevm[i]) u++; }
					picframes++; if (b) { picbad++; dotsbad += b; unexp += u; worst = std::max(worst, b); if (picbad <= 20) note("picture %ld: %ld dots differ, %ld also from the one before, first x %d y %d\n", k, b, u, fx, fy + 16); } else picok++;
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
	fprintf(res, "pictures %ld, %.1f s, switches %04x, timing %s\n", fr, clk / (double)CLK, dsw, as ? "MAME" : "board");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "frame interrupts %ld (missed %ld), handler mean %lld longest %lld cycles; sound ticks %ld (missed %ld); sound peak %u of 2046\n", vb, vblost, hn ? htot / hn : 0, hmax, ticks, lost, peak);
	fprintf(res, "position h %lld v %lld: dots before, in, after line sync %lld %lld %lld; lines before, in, after picture sync %.2f %.2f %.2f\n", num("hadj", 0), num("vadj", 0), hf / B(DOTS), hsw / B(DOTS), hback / B(DOTS), vf / (double)hsp, vsw / (double)hsp, vback / (double)hsp);
	if (cmp) {
		fprintf(res, "main writes %ld of %zu, different %ld, time %s\n", wm, nmm, wmbad, spread(hm).c_str());
		fprintf(res, "sound chip writes %ld of %zu, different %ld, time %s\n", ws, nms, wsbad, spread(hs).c_str());
		fprintf(res, "memory at each picture: equal %ld, equal within 60 cycles %ld, only old stack bytes different %ld, different %ld\n", ramok, ramlate, stk, rambad);
		fprintf(res, "pictures: equal %ld of %ld, different %ld, worst %ld dots, all %lld dots, of these unlike the picture before too %lld\n", picok, picframes, picbad, worst, dotsbad, unexp);
	}
	if (cmp) fprintf(res, "input reads %ld of %zu, other port %ld; sound ticks that met the switching of the interrupt and were decided as in MAME %ld\n", rdn, rd.size() / 2, rdbad, tick_other);
	fprintf(res, "writes to the ports:"); for (auto &x : ios) fprintf(res, " %04x:%ld", x.first, x.second); fprintf(res, "\n");
	fprintf(res, "other writes:"); for (auto &x : other) fprintf(res, " %04x:%ld", x.first, x.second); fprintf(res, "\n");
	if (num("pause", 0)) fprintf(res, "pauses %lld, together %.1f s\n", pauses, ptime / (double)CLK);
	fprintf(res, "dots %lld: read right after the edge and right before the next one different %lld\n", edges, edgebad);
	if (hsh) fclose(hsh);
	printf("%s done, %.1f pictures for each second of processor time\n", p.c_str(), fr / ((clock() - t0) / (double)CLOCKS_PER_SEC));
	fclose(res); fclose(dif); if (au) fclose(au); return 0;
}
